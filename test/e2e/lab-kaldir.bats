#!/usr/bin/env bats
# LAB e2e: uygulama başına kaldırma (<uyg>_kaldir_onizle, <uyg>_kaldir): yalnız kendi uygulaması gider, veri ve gizli değerler kalır, ikinci koşu
# changed=0, Redis Insight kuruluyken Redis kaldırılamaz. nginx ve mariadb NATIVE, redis, proxy ve redisui DOCKER kurulur. SIRALI testler.
# İmajlar internetten indirilir. Gerçek VM yerine GEÇMEZ. Ağda TLS'i araya giren yazılım varsa: LAB_CA_FILE=<kök sertifika.pem>
# DİKKAT: macOS bash 3.2 ile bats, testin ortasındaki başarısız [[ ]] ifadesini YOK SAYAR; bu yüzden her [[ ]] "|| false" ile biter.
# shellcheck disable=SC2016  # tek tırnak içindeki $ ifadeleri bilerek sunucuda genişler
load ortak

UYGULAMALAR="nginx mariadb redis proxy redisui"
anahtar() { local v; v=$(result | tr ' ' '\n' | sed -n "s/^$1=//p"); echo "${v:--}"; }
# sunucudaki her uygulamanın izi (işaretteki kayıt + konteyner kimliği/başlangıcı ya da servis durumu); "$1" hariç
iz() {
  lab sh -c '
    for u in nginx mariadb redis proxy redisui; do
      [ "$u" = "'"$1"'" ] && continue
      kayit=$(python3 -c "import json; d=json.load(open(\"/srv/homelab/.kurulum\")); print(json.dumps(d[\"yazilimlar\"].get(\"$u\"), sort_keys=True))" 2>/dev/null)
      kutu=$(docker inspect -f "{{.Id}} {{.State.Running}} {{.State.StartedAt}}" kurulum-$u 2>/dev/null)
      case $u in redis) s=redis-server ;; *) s=$u ;; esac
      echo "$u | $kayit | $kutu | $(systemctl is-active $s 2>/dev/null) | $(grep -i "^${u}_" /srv/homelab/.env | sha256sum | cut -c1-16)"
    done
    sha256sum /srv/homelab/redis/.env /srv/homelab/redisui/.env 2>/dev/null; true'
}
# kaldırılan uygulamaların VERİ ve gizli dosyaları (içerik özeti): kaldırma bunlara dokunmaz
veri() {
  lab sh -c 'cd / && sha256sum var/www/html/lab-iz etc/nginx/sites-available/kurulum var/lib/mariadb/lab-iz etc/mysql/mariadb.conf.d/99-kurulum.cnf \
    srv/homelab/redis/data/lab-iz srv/homelab/redis/.env srv/homelab/redis/compose.yml srv/homelab/proxy/data/lab-iz srv/homelab/proxy/data/database.sqlite \
    srv/homelab/proxy/letsencrypt/lab-iz srv/homelab/proxy/compose.yml srv/homelab/redisui/data/lab-iz srv/homelab/redisui/.env srv/homelab/redisui/compose.yml'
}
ozet() { lab sh -c 'sha256sum /srv/homelab/.kurulum /srv/homelab/.env; docker ps -a --format "{{.Names}} {{.ID}} {{.State}}" | sort; for s in nginx mariadb; do echo "$s $(systemctl is-active $s) $(dpkg-query -W -f="\${db:Status-Abbrev}" $s* 2>/dev/null | head -c3)"; done'; }
durum_hayir() { krun "$1_durum"; [ "$status" -eq 0 ] && [ "$(anahtar "$1_kurulu")" = hayir ]; }
# kaldir_bekle <uyg> <mod>: önizleme yazmaz; kaldırma yalnız kendisini götürür; ikinci koşu changed=0
kaldir_bekle() {
  local u=$1 mod=$2 once diger d
  d=$(veri) || return 1
  once=$(ozet)
  krun "${u}_kaldir_onizle" -e kurulum_yazilim=docker
  [ "$status" -eq 0 ] || return 1
  [[ "$(result)" == "SSHPOCKET_RESULT utility.${u}_kaldir_onizle yazilim=$u kuruluydu=evet mod=$mod surum="* ]] || return 1
  [ "$(anahtar degisen)" != 0 ] || return 1
  [[ "$output" == *"KALDIRILACAK ($u, $mod)"* && "$output" == *"KALACAK (silinmez)"* && "$output" == *"ETKİSİ"* ]] || return 1
  [ "$(ozet)" = "$once" ] || { echo "önizleme değiştirdi: $u" >&2; return 1; }
  diger=$(iz "$u")
  # kurulum_yazilim başka bir uygulamayı gösterse de hedef sabittir
  local baska=nginx; [ "$u" = nginx ] && baska=redis
  krun "${u}_kaldir" -e "kurulum_yazilim=$baska"
  [ "$status" -eq 0 ] || return 1
  [[ "$(result)" == "SSHPOCKET_RESULT utility.${u}_kaldir yazilim=$u kuruluydu=evet mod=$mod "* ]] || return 1
  [ "$(anahtar degisen)" != 0 ] || return 1
  durum_hayir "$u" || return 1
  [ "$(iz "$u")" = "$diger" ] || { echo "başka uygulama etkilendi:"; echo "$diger"; echo ---; iz "$u"; return 1; } >&2
  [ "$(veri)" = "$d" ] || { echo "veri değişti: $u" >&2; return 1; }
  once=$(ozet)
  for e in "${u}_kaldir_onizle" "${u}_kaldir"; do
    krun "$e"
    [ "$status" -eq 0 ] || return 1
    [ "$(recap_changed)" = 0 ] || return 1
    [[ "$(result)" == *" yazilim=$u kuruluydu=hayir mod=yok surum=yok degisen=0" ]] || return 1
    [[ "$output" == *"bu paketle kurulu değil"* ]] || return 1
  done
  [ "$(ozet)" = "$once" ] || return 1
}

setup_file() {
  : > "$BATS_FILE_TMPDIR/hepsi.log"
  "$BATS_TEST_DIRNAME/lab/up.sh" >&3
}

@test "temiz sunucu: on eylemin hepsi 'kurulu değil' der, hiçbir şey yazmaz" {
  for u in $UYGULAMALAR; do
    for e in "${u}_kaldir_onizle" "${u}_kaldir"; do
      krun "$e"
      [ "$status" -eq 0 ] || return 1
      [ "$(recap_changed)" = 0 ] || return 1
      [[ "$(result)" == "SSHPOCKET_RESULT utility.$e yazilim=$u kuruluydu=hayir mod=yok surum=yok degisen=0" ]] || return 1
      [[ "$output" == *"kaldırılacak bir şey yok"* ]] || return 1
    done
  done
  run lab sh -c 'test ! -e /srv/homelab && test ! -e /etc/kurulum && ! command -v docker >/dev/null && echo temiz'
  [ "$output" = temiz ]
}

@test "hazırlık: nginx ve mariadb native, redis, proxy ve redisui docker; veri izleri" {
  krun docker_kur
  [ "$status" -eq 0 ]
  krun nginx_kur -e kurulum_nginx_mod=native
  [ "$status" -eq 0 ]
  krun mariadb_kur -e kurulum_mariadb_mod=native
  [ "$status" -eq 0 ]
  krun redis_kur -e kurulum_redis_mod=docker
  [ "$status" -eq 0 ]
  krun proxy_kur
  [ "$status" -eq 0 ]
  krun redisui_kur
  [ "$status" -eq 0 ]
  lab sh -c 'for d in /var/www/html /var/lib/mariadb /srv/homelab/redis/data /srv/homelab/proxy/data /srv/homelab/proxy/letsencrypt /srv/homelab/redisui/data; do echo iz > "$d/lab-iz" || exit 1; done'
  run veri
  [ "$status" -eq 0 ]
}

@test "bağımlılık: Redis Insight kuruluyken redis_kaldir_onizle, redis_kaldir ve genel kaldir hiçbir şey değiştirmeden durur" {
  once=$(ozet; veri)
  for e in redis_kaldir_onizle redis_kaldir; do
    krun "$e"
    [ "$status" -ne 0 ] || return 1
    [[ "$output" == *"redis kaldırılamaz: kurulu redisui ona bağlı. Önce redisui_kaldir"* ]] || return 1
  done
  krun kaldir -e kurulum_yazilim=redis -e kurulum_redis_mod=docker
  [ "$status" -ne 0 ]
  [[ "$output" == *"Önce redisui_kaldir"* ]] || false
  [ "$(ozet; veri)" = "$once" ]
  [ "$(lab docker inspect -f '{{.State.Running}}' kurulum-redis)" = true ]
}

@test "nginx_kaldir (native): yalnız nginx; web kökü ve yapılandırma kalır; ikinci koşu changed=0" {
  kaldir_bekle nginx native
  run lab sh -c '! systemctl is-active -q nginx && ! dpkg-query -W -f="\${db:Status-Abbrev}" nginx 2>/dev/null | grep -q "^ii" && test ! -e /etc/nginx/sites-enabled/kurulum && echo gitti'
  [ "$output" = gitti ]
}

@test "mariadb_kaldir (native): yalnız MariaDB; veri dizini kalır" {
  kaldir_bekle mariadb native
  run lab sh -c '! systemctl is-active -q mariadb && ! dpkg-query -W -f="\${db:Status-Abbrev}" mariadb-server 2>/dev/null | grep -q "^ii" && test -d /var/lib/mariadb/mysql && echo gitti'
  [ "$output" = gitti ]
}

@test "proxy_kaldir (docker): yalnız proxy; hesap verisi ve sertifikalar kalır; önizleme siteleri uyarır; portlar boşalır" {
  krun proxy_kaldir_onizle
  [[ "$output" == *"TÜM siteler erişilemez"* && "$output" == *"letsencrypt/ (sertifikalar)"* ]] || false
  kaldir_bekle proxy docker
  run lab sh -c '! docker ps -a --format "{{.Names}}" | grep -qx kurulum-proxy && ! ss -ltnH | awk "{print \$4}" | grep -qE ":(80|443|81)$" && echo gitti'
  [ "$output" = gitti ]
}

@test "redisui_kaldir (docker): yalnız arayüz; anahtar ve veri kalır; Redis'e dokunulmaz" {
  kaldir_bekle redisui docker
  [ "$(lab docker inspect -f '{{.State.Running}}' kurulum-redis)" = true ]
}

@test "redis_kaldir (docker): arayüz kaldırılınca geçer; parola ve veri kalır" {
  krun redis_kaldir_onizle
  [[ "$output" == *"gizli değerler .env"* ]] || false
  kaldir_bekle redis docker
  run lab sh -c '! docker ps -a --format "{{.Names}}" | grep -qx kurulum-redis && ! grep -q "^REDIS_" /srv/homelab/.env && echo gitti'
  [ "$output" = gitti ]
}

@test "hepsi kaldırıldı: genel özet yalnız Docker'ı bildirir; hiçbir ortak bağlantı anahtarı kalmaz" {
  krun kurulum_durum
  [ "$(anahtar kurulu) $(anahtar portlar)" = "docker:native yok" ]
  for u in $UYGULAMALAR; do
    [ "$(anahtar "${u}_kurulu")" = hayir ] || return 1
  done
  run lab sh -c 'command -v docker >/dev/null && ! grep -qE "^(NGINX|MARIADB|REDIS)_" /srv/homelab/.env && echo tamam'
  [ "$output" = tamam ]
}

@test "yeniden kurulum aynı parola ve veriyle açılır" {
  once=$(lab sha256sum /srv/homelab/redis/.env /srv/homelab/redisui/.env)
  krun redis_kur -e kurulum_redis_mod=docker
  [ "$status" -eq 0 ]
  krun redisui_kur
  [ "$status" -eq 0 ]
  [ "$(lab sha256sum /srv/homelab/redis/.env /srv/homelab/redisui/.env)" = "$once" ]
  [ "$(lab cat /srv/homelab/redis/data/lab-iz)" = iz ]
}

@test "PAROLA SIZMIYOR (ayrıntılı çıktı ve fark dahil) ve TEMİZ ÇIKTI" {
  krun redisui_kaldir_onizle -v
  krun redisui_kaldir -v --diff
  krun redis_kaldir_onizle -v
  krun redis_kaldir -v --diff
  [ "$status" -eq 0 ]
  for f in redis/.env:REDIS_PASSWORD redisui/.env:RI_ENCRYPTION_KEY; do
    d=$(lab sh -c "sed -n 's/^${f#*:}=//p' /srv/homelab/${f%:*}")
    [ "${#d}" -ge 24 ] || return 1
    run grep -cF -- "$d" "$BATS_FILE_TMPDIR/hepsi.log"
    [ "$output" = 0 ] || return 1
  done
  run beklenmeyen_uyarilar "$BATS_FILE_TMPDIR/hepsi.log"
  echo "$output" >&3
  [ "$status" -eq 1 ]
}
