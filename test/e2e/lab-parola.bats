#!/usr/bin/env bats
# LAB e2e: ayar kartlarının parola bildirimi (setting_cards[].secret). Yol component.json'dan okunur, sunucuda KeyLab'ın okuma kurallarıyla
# (kök dosyanın ilk satırı + göreli dosya; key varsa "AD=değer", yoksa ilk satır) alınan değerle uygulamaya GERÇEKTEN giriş yapılır.
# Parola LAB sunucusundan ÇIKMAZ ve hiçbir test çıktısına yazılmaz: okuma ve giriş aynı sunucu komutunda yapılır. Ana klasör bilerek varsayılan değil.
# SIRALI testler. Gerçek VM ve KeyLab yerine GEÇMEZ. LAB_CA_FILE=<kök sertifika.pem>
# DİKKAT: macOS bash 3.2 ile bats, testin ortasındaki başarısız [[ ]] ifadesini YOK SAYAR; bu yüzden her [[ ]] "|| false" ile biter.
# shellcheck disable=SC2016  # tek tırnak içindeki $ ifadeleri bilerek sunucuda genişler
load ortak

ANA=/srv/parola-lab
# KeyLab'ın sunucuda sudo altında koştuğu okuma ile aynı kurallar: $1 kök dosyası, $2 dosya, $3 anahtar
OKUYUCU='set -eu
f="$2"
if [ -n "$1" ]; then
  [ -r "$1" ] || exit 21
  k=$(head -n 1 -- "$1")
  case "$k" in /*) ;; *) exit 22 ;; esac
  case "$k" in *..*|*[!A-Za-z0-9_./-]*) exit 22 ;; esac
  f="$k/$2"
fi
[ -f "$f" ] || exit 23
if [ -n "$3" ]; then sed -n "s/^$3=//p" "$f" | head -n 1; else head -n 1 -- "$f"; fi'
# bildirim <kart> <alan>: component.json'daki secret alanı (yoksa boş)
bildirim() {
  "${PYTHON:-python3}" -c 'import json,sys; c=json.load(open(sys.argv[1], encoding="utf-8")); print([k for k in c["setting_cards"] if k["id"]==sys.argv[2]][0]["secret"].get(sys.argv[3], ""))' \
    "$BATS_TEST_DIRNAME/../../component.json" "$1" "$2"
}
# parolayla <kart> <komut>: parolayı sunucuda bildirimden okur ve <komut>'a standart girdiden verir; çıkış: okuma hatası kodu (21/22/23/30) ya da komutunki
parolayla() {
  local r f k
  r=$(bildirim "$1" root_file); f=$(bildirim "$1" file); k=$(bildirim "$1" key)
  docker exec -e "OKUYUCU=$OKUYUCU" -e "KOMUT=$2" kurulum-lab sh -c 'p=$(sh -c "$OKUYUCU" okuyucu "$1" "$2" "$3") || exit $?; [ -n "$p" ] || exit 30; printf "%s\n" "$p" | sh -c "$KOMUT"' parolayla "$r" "$f" "$k"
}
# yanlis <komut>: aynı komut YANLIŞ parolayla (girişin gerçekten parola istediğinin kanıtı)
yanlis() { docker exec -e "KOMUT=$1" kurulum-lab sh -c 'printf "yanlis-parola-denemesi\n" | sh -c "$KOMUT"'; }
REDIS_AG='docker exec -i kurulum-redis sh -c '\''IFS= read -r p || true; REDISCLI_AUTH="$p" redis-cli -h kurulum-redis ping 2>&1'\'''
REDIS_NATIVE='IFS= read -r p || true; REDISCLI_AUTH="$p" redis-cli -h 127.0.0.1 -p 6379 ping 2>&1'
MARIADB_AG='docker exec -i kurulum-mariadb sh -c '\''IFS= read -r p || true; MYSQL_PWD="$p" mariadb --protocol=TCP -h kurulum-mariadb -uroot -N -e "select 41+1" 2>&1'\'''
MARIADB_NATIVE='IFS= read -r p || true; MYSQL_PWD="$p" mariadb --protocol=TCP -h 127.0.0.1 -uroot -N -e "select 41+1" 2>&1'
PIHOLE='docker exec -i kurulum-pihole sh -c '\''IFS= read -r p || true; printf "{\"password\":\"%s\"}" "$p" | curl -s -m 10 --data-binary @- http://127.0.0.1/api/auth | grep -c "\"valid\":true"'\'''
kur() { krun "$@" -e "kurulum_ana_klasor=$ANA"; }

setup_file() {
  : > "$BATS_FILE_TMPDIR/hepsi.log"
  "$BATS_TEST_DIRNAME/lab/up.sh" >&3
}

@test "kurulum yokken üç bildirim de okunamaz (kök dosya yok)" {
  for k in redis mariadb pihole; do
    run parolayla "$k" cat
    [ "$status" -eq 21 ] || { echo "$k: $status" >&2; return 1; }
    [ "$output" = "" ] || return 1
  done
}

@test "hazırlık: varsayılan olmayan ana klasörde docker redis, mariadb ve pihole; kök dosya ana klasörü tutar" {
  kur docker_kur
  [ "$status" -eq 0 ]
  kur redis_kur -e kurulum_redis_mod=docker
  [ "$status" -eq 0 ]
  kur mariadb_kur -e kurulum_mariadb_mod=docker
  [ "$status" -eq 0 ]
  kur pihole_kur
  [ "$status" -eq 0 ]
  for k in redis mariadb pihole; do
    [ "$(bildirim "$k" root_file)" = /etc/kurulum/ana ] || return 1
  done
  [ "$(lab cat /etc/kurulum/ana)" = "$ANA" ]
}

@test "redis: bildirilen dosyadaki parola ortak ağdan Redis'e giriş yapar; yanlış parola giremez" {
  run parolayla redis "$REDIS_AG"
  [ "$status" -eq 0 ]
  [ "$output" = PONG ]
  run yanlis "$REDIS_AG"
  [[ "$output" != *PONG* ]] || false
}

@test "mariadb: bildirilen dosyadaki parola root ile TCP'den giriş yapar; yanlış parola giremez" {
  run parolayla mariadb "$MARIADB_AG"
  [ "$status" -eq 0 ]
  # istemci, parola ortam değişkeniyle verilince ayrıca bir uyarı satırı basar: sonuç son satırdır
  [ "$(printf '%s\n' "$output" | tail -n1)" = 42 ]
  run yanlis "$MARIADB_AG"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Access denied"* ]] || false
}

@test "pihole: bildirilen dosyanın ilk satırı arayüz girişinde geçerlidir; yanlış parola geçersiz" {
  run parolayla pihole "$PIHOLE"
  [ "$status" -eq 0 ]
  [ "$output" = 1 ]
  run yanlis "$PIHOLE"
  [ "$output" = 0 ]
}

@test "native redis: aynı bildirim native Redis'in parolasını verir" {
  kur redis_kaldir
  [ "$status" -eq 0 ]
  kur redis_kur -e kurulum_redis_mod=native
  [ "$status" -eq 0 ]
  run parolayla redis "$REDIS_NATIVE"
  [ "$status" -eq 0 ]
  [ "$output" = PONG ]
  run yanlis "$REDIS_NATIVE"
  [[ "$output" != *PONG* ]] || false
}

@test "native mariadb: docker'dan kalan dosyadaki parola GEÇMEZ (root parolasız, sudo ile); dosya yoksa 'dosya yok'" {
  kur mariadb_kaldir
  [ "$status" -eq 0 ]
  kur mariadb_kur -e kurulum_mariadb_mod=native
  [ "$status" -eq 0 ]
  [ "$(lab mariadb -N -e 'select 41+1')" = 42 ]
  run parolayla mariadb "$MARIADB_NATIVE"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Access denied"* ]] || false
  # hiç docker kullanılmamış native kurulum: dosya yoktur
  lab mv "$ANA/mariadb/.env" "$ANA/mariadb/.env.lab"
  run parolayla mariadb cat
  lab mv "$ANA/mariadb/.env.lab" "$ANA/mariadb/.env"
  [ "$status" -eq 23 ]
}

@test "PAROLA HİÇBİR ÇIKTIDA YOK (ayrıntılı okumalar dahil) ve TEMİZ ÇIKTI" {
  for e in redis_durum mariadb_durum pihole_durum kurulum_durum; do
    kur "$e" -v
    [ "$status" -eq 0 ] || return 1
  done
  # /tmp sunucuda tmpfs olabilir (docker cp oraya yazamaz)
  docker cp "$BATS_FILE_TMPDIR/hepsi.log" kurulum-lab:/root/lab-hepsi.log
  [ "$(lab sh -c 'grep -c SSHPOCKET_RESULT /root/lab-hepsi.log')" -ge 4 ]
  for k in redis mariadb pihole; do
    # karşılaştırma sunucuda yapılır: değer bu bilgisayara gelmez
    run parolayla "$k" 'IFS= read -r p; [ "${#p}" -ge 24 ] || exit 31; printf "%s\n" "$p" | grep -cF -f - /root/lab-hepsi.log'
    [ "$output" = 0 ] || { echo "$k: $output" >&2; return 1; }
  done
  lab rm /root/lab-hepsi.log
  run beklenmeyen_uyarilar "$BATS_FILE_TMPDIR/hepsi.log"
  echo "$output" >&3
  [ "$status" -eq 1 ]
}
