#!/usr/bin/env bats
# roles/pihole/files/pihole_ag.py birim testleri (yerel; sunucu gerekmez). "ip" ve "ss" SAHTEDİR; çıktıları gerçek komutların biçimindedir.
# DİKKAT: macOS bash 3.2 ile bats, testin ortasındaki başarısız [[ ]] ifadesini YOK SAYAR; bu yüzden her [[ ]] "|| false" ile biter.
# shellcheck disable=SC2016  # sahte komutların içindeki $ ifadeleri bilerek yazıldığı gibi kalır
SCRIPT="$BATS_TEST_DIRNAME/../roles/pihole/files/pihole_ag.py"

setup() {
  PY=$(command -v "${PYTHON:-python3}")
  D="$BATS_TEST_TMPDIR"; B="$D/bin"; LOG="$D/cagri.log"
  mkdir -p "$B"; : > "$LOG"
  sahte ip 'case "$3" in addr) /bin/cat '"$D"'/addr; exit $(/bin/cat '"$D"'/addr.rc) ;; route) /bin/cat '"$D"'/route; exit $(/bin/cat '"$D"'/route.rc) ;; esac; exit 9'
  sahte ss '/bin/cat '"$D"'/ss; exit $(/bin/cat '"$D"'/ss.rc)'
  echo 0 > "$D/addr.rc"; echo 0 > "$D/route.rc"; echo 0 > "$D/ss.rc"; : > "$D/ss"
  adres "eth0 192.168.88.10/24"
  rota "default via 192.168.88.1 dev eth0 proto static"
}
sahte() { printf '#!/bin/sh\necho "%s $*" >> %s\n%s\n' "$1" "$LOG" "$2" > "$B/$1"; chmod +x "$B/$1"; }
# adres "<arayüz> <adres/önek> [dynamic]" ...  -> geri döngü + verilenler
adres() {
  printf '1: lo    inet 127.0.0.1/8 scope host lo\\       valid_lft forever preferred_lft forever\n' > "$D/addr"
  local n=2 s dev a d
  for s in "$@"; do
    read -r dev a d <<< "$s"
    printf '%s: %s    inet %s brd 255.255.255.255 scope global %s %s\\       valid_lft forever preferred_lft forever\n' "$n" "$dev" "$a" "$d" "$dev" >> "$D/addr"
    n=$((n + 1))
  done
}
rota() { printf '%s\n' "$@" > "$D/route"; }
# dinleyen "<proto> <adres:port>" ...
dinleyen() { : > "$D/ss"; local s; for s in "$@"; do printf '%s LISTEN 0 128 %s 0.0.0.0:*\n' "${s%% *}" "${s#* }" >> "$D/ss"; done; }
oku() { PATH="$B" "$PY" -I - "{\"ek_yol\":\"\",\"bagli\":\"${1:-}\"}" < "$SCRIPT"; }
alan() { "$PY" -I -c 'import json,sys; print(json.dumps(json.loads(sys.argv[1])[sys.argv[2]], ensure_ascii=False, separators=(",",":")))' "$(oku "${2:-}")" "$1"; }
bekle() { local g; g=$(alan "$1" "${3:-}"); [ "$g" = "$2" ] || { echo "$1 beklenen: $2  gelen: $g" >&2; cat "$D/addr" "$D/route" "$D/ss" >&2; return 1; }; }

@test "yerel adres: varsayılan rotanın arayüzündeki RFC1918 adresi; diğer arayüzler seçilmez" {
  adres "docker0 172.17.0.1/16" "eth0 192.168.88.10/24" "wg0 10.9.0.2/24"
  bekle adres '"192.168.88.10"'
  bekle genel '[]'
  bekle hata '""'
}

@test "aynı arayüzde birden çok adres: rotanın kaynak adresi (src) seçilir; en düşük metrikli rota geçerlidir" {
  adres "eth0 192.168.88.10/24" "eth0 192.168.88.11/24" "eth1 10.0.0.5/24"
  rota "default via 192.168.88.1 dev eth0 src 192.168.88.11 metric 100"
  bekle adres '"192.168.88.11"'
  rota "default via 192.168.88.1 dev eth0 metric 200" "default via 10.0.0.1 dev eth1 metric 50"
  bekle adres '"10.0.0.5"'
}

@test "yerel adres yok: varsayılan rota yok, CGNAT, link-local ya da genel adres seçilmez" {
  rota ""; bekle adres null
  rota "default via 100.64.0.1 dev eth0"
  for a in 100.64.0.10/10 169.254.1.2/16 203.0.113.9/24 198.18.0.5/15; do
    adres "eth0 $a"; bekle adres null || return 1
  done
}

@test "genel IPv4: herhangi bir arayüzdeki genel adres bildirilir (yerel adres olsa da)" {
  adres "eth0 192.168.88.10/24" "eth1 8.8.4.4/32"
  bekle genel '["8.8.4.4"]'
  bekle adres '"192.168.88.10"'
}

@test "dhcp/sabit: süreli (dynamic) adres dhcp; bağlı adres verilirse o değerlendirilir; yoksa unknown" {
  bekle dhcp '"sabit"'
  adres "eth0 192.168.88.10/24 dynamic" "eth1 10.0.0.5/24"
  bekle dhcp '"dhcp"'
  bekle dhcp '"sabit"' 10.0.0.5
  bekle dhcp '"unknown"' 192.168.88.99
}

@test "53 dolu: aynı adres, 0.0.0.0 ve çift yığın dinleyici (tcp ve udp)" {
  dinleyen "tcp 192.168.88.10:53"; bekle dolu53 '["tcp 192.168.88.10:53"]'
  dinleyen "udp 0.0.0.0:53"; bekle dolu53 '["udp 0.0.0.0:53"]'
  dinleyen "tcp *:53"; bekle dolu53 '["tcp *:53"]'
  dinleyen "udp 192.168.88.10%eth0:53"; bekle dolu53 '["udp 192.168.88.10%eth0:53"]'
}

@test "53 boş sayılır: systemd-resolved (127.0.0.53/54), başka adres, yalnız IPv6 ve başka port" {
  dinleyen "udp 127.0.0.53%lo:53" "tcp 127.0.0.54:53" "tcp 172.17.0.1:53" "tcp [::]:53" "tcp 192.168.88.10:5353" "tcp 0.0.0.0:530"
  bekle dolu53 '[]'
}

@test "okunamadı: komut hata verir, yok ya da anlaşılmayan çıktı -> adres ve genel null" {
  for k in addr route ss; do
    echo 1 > "$D/$k.rc"; bekle adres null || return 1; bekle genel null || return 1
    [[ "$(alan hata)" == *"hata verdi"* ]] || return 1
    echo 0 > "$D/$k.rc"
  done
  printf 'bozuk satir\n' > "$D/addr"; bekle genel null
  : > "$D/addr"; bekle genel null
  adres "eth0 192.168.88.10/24"; rm "$B/ss"; bekle adres null
}

@test "SALT OKUNUR: yalnız üç okuma komutu" {
  oku >/dev/null
  [ "$(sort "$LOG")" = "$(printf 'ip -4 -o addr show\nip -4 -o route show default\nss -lntuH')" ]
}
