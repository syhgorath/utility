#!/usr/bin/env bash
# Statik denetim (konteyner gerektirmez): veri güvenliği ve ufw ilkesi desenleri playbook/rollerde YOK. Kural: taslak §2, §6.
# shellcheck source=test/lib.sh
. "$(dirname "$0")/lib.sh"
# SRC: boşluksuz yol listesi; aşağıda bilerek kelimelere bölünür (SC2086)
SRC=$(find "$ROOT/playbooks" "$ROOT/roles" -type f \( -name '*.yml' -o -name '*.j2' \) | sort)
yok() {  # ad, desen
  local hit
  # shellcheck disable=SC2086
  hit=$(grep -nE -- "$2" $SRC | grep -vE '^[^:]+:[0-9]+:\s*#' | grep -vE "(msg|fail_msg|description): " || true)
  if [ -z "$hit" ]; then ok "$1"; else bad "$1: $hit"; fi
}
yok "compose down -v yok" 'compose[^|#]* down[^|#]*(-v|--volumes)'
yok "apt purge yok (purge: true / apt-get purge)" 'purge: *(true|yes)|apt(-get)? +purge'
yok "latest etiketi yok" ':latest|image: *[a-z]+ *$'
yok "adlandırılmış volume yok (volumes: üst düzey)" '^volumes:'
yok "ufw'ye yazılmıyor (ufw modülü/komutu)" 'community\.general\.ufw|ansible\.builtin\.ufw|ufw +(allow|deny|limit|enable|insert|delete|route)'
yok "docker grubuna kullanıcı eklenmiyor" 'groups: *docker|usermod .*docker|append: *true.*docker'
yok "docker.sock mount yok" 'docker\.sock'
# kabuktaki "${ ... #" Jinja'da yorum başlangıcıdır: görev dosyası yüklenemez ve bunu syntax-check görmez (dinamik include)
yok "kabuk uzunluk/kırpma ifadesi \${#...} yok (Jinja yorumu sayılır)" '\$\{#'
yok "privileged konteyner yok" 'privileged: *true'
# Nginx Proxy Manager bu değişkenlerdeki parolayı günlüğe yazar; paket NPM hesabı oluşturmaz
yok "NPM yönetici parolası verilmiyor (INITIAL_ADMIN_*)" 'INITIAL_ADMIN_'
# kullanım koşulları kullanıcı adına onaylanmaz (Redis Insight ve benzerleri)
yok "koşul/lisans önceden onaylanmıyor (ACCEPT_TERMS, ACCEPT_EULA)" 'ACCEPT_(TERMS|EULA|LICENSE)'
# gizli değer: parola üreten ve yazan görevler no_log
n=$(grep -c 'no_log: true' "$ROOT/roles/env_dosyalari/tasks/gizli.yml")
if [ "$n" -ge 4 ]; then ok "gizli.yml görevleri no_log"; else bad "gizli.yml no_log sayısı $n (<4)"; fi
# shellcheck disable=SC2086
if grep -q 'lookup(.password' $SRC; then bad "controller'da parola üretimi (lookup password) var"; else ok "parola controller'da üretilmiyor"; fi
# compose şablonlarında parola yok, env_file kullanılıyor
for t in mariadb redis; do
  if grep -qiE 'PASSWORD: *[^"$ ]|PASSWORD=[A-Za-z0-9]' "$ROOT/roles/$t/templates/compose.yml.j2"; then bad "$t compose şablonunda sabit parola"; else ok "$t compose şablonunda parola yok"; fi
done
# Redis Insight: parola ve şifreleme anahtarı compose'a (environment) yazılmaz, yalnız env_file (.env 0600)
ri="$ROOT/roles/redisui/templates/compose.yml.j2"
if grep -vE '^\s*#' "$ri" | grep -qiE 'PASSWORD|ENCRYPTION_KEY'; then bad "redisui compose şablonunda parola/anahtar değişkeni"; else ok "redisui compose şablonunda parola/anahtar yok"; fi
if grep -qE '^ +env_file: \.env$' "$ri"; then ok "redisui compose env_file kullanıyor"; else bad "redisui compose env_file: .env kullanmıyor"; fi
# ansible.cfg: ssh pipelining açık kalır (silinirse her görev dosya kopyalar, koşular belirgin yavaşlar; sunucuda 'Defaults requiretty' sınırı README'de)
pl=$("$PY" -I -c 'import configparser,sys; c=configparser.ConfigParser(interpolation=None); c.read(sys.argv[1], encoding="utf-8"); print(c.get("ssh_connection", "pipelining", fallback="yok"))' "$ROOT/ansible.cfg")
expect_eq "ansible.cfg [ssh_connection] pipelining açık" "True" "$pl"
# LAB temiz çıktı denetimi: yalnız tek, tam remote_tmp satırı serbest; başka her uyarı hâlâ yakalanır
# shellcheck source=test/e2e/uyari.bash
. "$ROOT/test/e2e/uyari.bash"
rt='[WARNING]: Module remote_tmp /root/.ansible/tmp did not exist and was created with a mode of 0700, this may cause issues when running as another user. To avoid this, create the remote_tmp dir with the correct permissions manually'
uyari_dene() {  # ad, beklenen çıkış (0 = uyarı yakalandı, 1 = temiz), günlük satırları...
  local ad="$1" beklenen="$2"; shift 2
  printf '%s\n' "$@" > "$TMP/uyari.log"; beklenmeyen_uyarilar "$TMP/uyari.log" >/dev/null; expect_eq "$ad" "$beklenen" "$?"
}
uyari_dene "uyarı: izinli remote_tmp satırı temiz sayılır" 1 'TASK [x]' "$rt" 'ok: [lab]'
uyari_dene "uyarı: başka [WARNING] yakalanır" 0 '[WARNING]: Platform linux on host lab is using the discovered Python interpreter'
uyari_dene "uyarı: [DEPRECATION WARNING] yakalanır" 0 '[DEPRECATION WARNING]: x'
uyari_dene "uyarı: izinli satırın yanındaki başka uyarı yakalanır" 0 "$rt" '[WARNING]: x'
uyari_dene "uyarı: başka dizin için remote_tmp uyarısı yakalanır" 0 "${rt/\/root/\/home\/x}"
uyari_dene "uyarı: izinli satıra eklenen metin yakalanır" 0 "$rt [WARNING]: x"
printf '%s\n' "$rt" '[WARNING]: x' > "$TMP/uyari.log"
expect_eq "uyarı: yalnız beklenmeyen satır numarasıyla bildirilir" '2:[WARNING]: x' "$(beklenmeyen_uyarilar "$TMP/uyari.log")"
beklenmeyen_uyarilar "$TMP/yok.log" >/dev/null 2>&1; expect_eq "uyarı: günlük yoksa temiz SAYILMAZ" 2 "$?"
# Docker anahtar parmak izi
fp=$(docker run --rm -i ubuntu:26.04 bash -c 'apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq gnupg >/dev/null 2>&1; gpg --show-keys --with-colons /dev/stdin 2>/dev/null' < "$ROOT/roles/docker_taban/files/docker.asc" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')
if [ -n "$fp" ]; then
  beklenen_fp=$(sed -n 's/^kurulum_docker_anahtar_parmak_izi: "\(.*\)"$/\1/p' "$ROOT/roles/docker_taban/defaults/main.yml")
  expect_eq "Docker depo anahtarı parmak izi (roles/docker_taban/defaults ile aynı)" "$beklenen_fp" "$fp"
else
  echo "  atlandı: Docker yok, parmak izi doğrulanamadı"
fi
finish
