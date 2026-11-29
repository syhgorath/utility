#!/usr/bin/env bats
# LAB e2e: Pi-hole (pihole_onizle, pihole_kur, pihole_yukselt, pihole_durum, pihole_kaldir_onizle, pihole_kaldir): yalnız yerel adreste DNS, ad çözümü,
# genel IP ve port çakışmasında durma, parolanın gizliliği. Pi-hole'a PAROLAYLA GİRİLMEZ (yalnız oturumsuz yanıt okunur). İmajlar ve engel listesi
# internetten indirilir; dış ad çözümü internet ister. SIRALI testler. Gerçek VM ve yönlendirici yerine GEÇMEZ. LAB_CA_FILE=<kök sertifika.pem>
# DİKKAT: macOS bash 3.2 ile bats, testin ortasındaki başarısız [[ ]] ifadesini YOK SAYAR; bu yüzden her [[ ]] "|| false" ile biter.
# shellcheck disable=SC2016  # tek tırnak içindeki $ ifadeleri bilerek sunucuda genişler
load ortak

anahtar() { local v; v=$(result | tr ' ' '\n' | sed -n "s/^$1=//p"); echo "${v:--}"; }
lab_ip() { lab sh -c "ip -4 -o addr show eth0 | awk '{print \$4}' | head -n1 | cut -d/ -f1"; }
yayin() { lab docker port kurulum-pihole 2>/dev/null | sort | tr '\n' ' ' | sed 's/ $//'; }
kimlik() { lab docker inspect -f '{{.Id}} {{.State.StartedAt}}' kurulum-pihole; }
ozet() { lab sh -c 'sha256sum /srv/homelab/.kurulum /srv/homelab/.env /srv/homelab/pihole/compose.yml /srv/homelab/pihole/yonetici-parolasi /etc/resolv.conf 2>/dev/null; docker ps -a --format "{{.Names}} {{.Image}}" 2>/dev/null | sort'; }
yazilmadi() { lab sh -c 'test ! -e /srv/homelab/pihole && ! docker ps -a --format "{{.Names}}" 2>/dev/null | grep -q kurulum-pihole && echo temiz'; }
parola_ozeti() { lab sha256sum /srv/homelab/pihole/yonetici-parolasi | cut -d' ' -f1; }
# 53 numaralı portu dinleyen adresler (taklit 127.0.0.53 hariç)
dinleyen53() { lab sh -c "ss -lntuH 'sport = :53' | awk '{print \$1\" \"\$5}' | grep -v ' 127[.]0[.]0[.]53' | sort | tr '\n' ' ' | sed 's/ \$//'"; }
# DNS sorgusu: dns <nerede: ic|dis> <ad> [A|AAAA] [udp|tcp]  -> "rcode=<n> an=<adresler|->" ya da "yanit-yok"
dns() {
  local nerede=$1 ad=$2 tur=${3:-A} yol=${4:-udp} ip img
  ip=$(lab_ip)
  local betik='
import socket, struct, sys
sunucu, ad, tur, yol = sys.argv[1:5]
t = {"A": 1, "AAAA": 28}[tur]
paket = struct.pack(">HHHHHH", 4660, 0x0100, 1, 0, 0, 0) + b"".join(bytes([len(p)]) + p.encode() for p in ad.split(".")) + b"\0" + struct.pack(">HH", t, 1)
try:
    if yol == "tcp":
        s = socket.create_connection((sunucu, 53), 5); s.sendall(struct.pack(">H", len(paket)) + paket)
        n = struct.unpack(">H", s.recv(2))[0]; y = b""
        while len(y) < n: y += s.recv(n - len(y))
    else:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.settimeout(5); s.sendto(paket, (sunucu, 53)); y = s.recv(4096)
except OSError:
    print("yanit-yok"); sys.exit(0)
_, bayrak, soru, cevap = struct.unpack(">HHHH", y[:8]); i = 12
def atla(i):
    while y[i]:
        if y[i] >= 192: return i + 2
        i += y[i] + 1
    return i + 1
for _ in range(soru): i = atla(i) + 4
adresler = []
for _ in range(cevap):
    i = atla(i); tip, _, _, boy = struct.unpack(">HHIH", y[i:i + 10]); i += 10
    if tip == 1: adresler.append(socket.inet_ntoa(y[i:i + boy]))
    if tip == 28: adresler.append(socket.inet_ntop(socket.AF_INET6, y[i:i + boy]))
    i += boy
print("rcode=%d an=%s" % (bayrak & 15, ",".join(sorted(adresler)) or "-"))
'
  if [ "$nerede" = dis ]; then
    img=$(docker inspect -f '{{.Config.Image}}' kurulum-lab)
    docker run --rm --entrypoint python3 "$img" -c "$betik" "$ip" "$ad" "$tur" "$yol"
  else
    docker exec kurulum-lab python3 -c "$betik" "$ip" "$ad" "$tur" "$yol"
  fi
}
# LAB sunucusunun dışından TCP bağlantısı
disaridan() {
  local ip img
  ip=$(lab_ip); img=$(docker inspect -f '{{.Config.Image}}' kurulum-lab)
  docker run --rm --entrypoint timeout "$img" 5 bash -c "</dev/tcp/$ip/$1" 2>/dev/null
}
ftl() { lab docker exec kurulum-pihole pihole-FTL --config "$1"; }
dinle() { lab systemd-run --quiet --unit="lab-dinle-$1" python3 -c "import socket, time; s = socket.socket(socket.AF_INET, socket.$2); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(('$3', $4)); s.listen() if '$2' == 'SOCK_STREAM' else None; time.sleep(600)"; sleep 1; }
dinlemeyi_birak() { lab systemctl stop "lab-dinle-$1"; }
beklenen_durum() {  # <kurulu> <port> <surum> <dns> <adres> <arayuz> <alan> <hedef> <ust> <ip> <duvar>
  krun pihole_durum
  [ "$status" -eq 0 ] || return 1
  [ "$(recap_changed)" = 0 ] || return 1
  local mod=docker; [ "$1" = hayir ] && mod=yok
  local g
  g="SSHPOCKET_RESULT utility.pihole_durum ana_durum=$(anahtar ana_durum) pihole_kurulu=$1 pihole_mod=$mod pihole_port=$2 pihole_surum=$3 pihole_dns=$4 pihole_adres=$5 pihole_arayuz=$6 pihole_alan=$7 pihole_hedef=$8 pihole_ust_dns=$9 pihole_ip=${10} pihole_duvar=${11}"
  [ "$(result)" = "$g" ] || { echo "beklenen: $g"; echo "gelen:    $(result)"; return 1; } >&2
}

setup_file() {
  : > "$BATS_FILE_TMPDIR/hepsi.log"
  "$BATS_TEST_DIRNAME/lab/up.sh" >&3
  docker exec kurulum-lab sh -c 'DEBIAN_FRONTEND=noninteractive apt-get install -y -q curl >/dev/null 2>&1'
}

@test "temiz sunucu: pihole yok; genel özet pihole_kurulu=hayir; kaldırma 'kurulu değil' der" {
  beklenen_durum hayir yok yok yok yok yok yok yok yok yok gerekmez
  krun kurulum_durum
  [ "$(anahtar pihole_kurulu)" = hayir ]
  krun pihole_kaldir
  [ "$status" -eq 0 ]
  [ "$(recap_changed)" = 0 ]
}

@test "Docker yokken pihole_onizle ve pihole_kur açık mesajla durur, hiçbir şey yazmaz" {
  for e in pihole_onizle pihole_kur; do
    krun "$e"
    [ "$status" -ne 0 ] || return 1
    [[ "$output" == *"Docker taban kurulumunu"* ]] || return 1
  done
  run lab sh -c 'test ! -e /srv/homelab && test ! -e /etc/kurulum && ! command -v docker >/dev/null && echo temiz'
  [ "$output" = temiz ]
}

@test "genel IPv4 varsa durur, hiçbir şey yazmaz" {
  krun docker_kur
  [ "$status" -eq 0 ]
  once=$(ozet)
  lab ip addr add 11.22.33.44/32 dev eth0
  for e in pihole_onizle pihole_kur; do
    krun "$e"
    [ "$status" -ne 0 ] || { lab ip addr del 11.22.33.44/32 dev eth0; return 1; }
    [[ "$output" == *"genel IPv4 adresi var (11.22.33.44)"* ]] || { lab ip addr del 11.22.33.44/32 dev eth0; return 1; }
  done
  lab ip addr del 11.22.33.44/32 dev eth0
  [ "$(ozet)" = "$once" ]
  [ "$(yazilmadi)" = temiz ]
}

@test "yerel adreste 53 doluysa durur (aynı adreste UDP, 0.0.0.0'da TCP)" {
  once=$(ozet)
  ip=$(lab_ip)
  dinle udp SOCK_DGRAM "$ip" 53
  krun pihole_kur
  dinlemeyi_birak udp
  [ "$status" -ne 0 ]
  [[ "$output" == *"53 numaralı port dolu: udp $ip:53"* ]] || false
  dinle tcp SOCK_STREAM 0.0.0.0 53
  krun pihole_onizle
  dinlemeyi_birak tcp
  [ "$status" -ne 0 ]
  [[ "$output" == *"53 numaralı port dolu: tcp 0.0.0.0:53"* ]] || false
  [ "$(ozet)" = "$once" ]
  [ "$(yazilmadi)" = temiz ]
}

@test "geçersiz değerler reddedilir (arayüz, port, alan, enjeksiyon, hedef, üst DNS, sürüm)" {
  for a in kurulum_pihole_arayuz=otomatik kurulum_pihole_arayuz_port=80 kurulum_pihole_arayuz_port=443 kurulum_pihole_arayuz_port=53 \
           '{"kurulum_pihole_alan":"lab;x"}' '{"kurulum_pihole_alan":"a b"}' '{"kurulum_pihole_alan":"Lab.home.arpa"}' '{"kurulum_pihole_alan":"lab/x"}' \
           '{"kurulum_pihole_alan":"lab.home.arpa\nserver=1.2.3.4"}' '{"kurulum_pihole_alan_hedef":"sunucu.lab"}' '{"kurulum_pihole_alan_hedef":"10.0.0.1\n"}' \
           '{"kurulum_pihole_ust_dns":["dns.google"]}' '{"kurulum_pihole_ust_dns":[]}' '{"kurulum_pihole_ust_dns":"1.1.1.1"}' \
           '{"kurulum_pihole_ust_dns":["1.1.1.1\nx"]}' kurulum_pihole_surum=2026.10.1; do
    krun pihole_kur -e "$a"
    [ "$status" -ne 0 ] || { echo "kabul edildi: $a" >&2; return 1; }
  done
  [ "$(yazilmadi)" = temiz ]
}

@test "pihole_onizle yazmaz; pihole_kur: 53 yalnız yerel adreste, çözümleyici ayarı değişmez, DHCP/NTP kapalı, parola yalnız 0600 dosyada" {
  # systemd-resolved taklidi: 127.0.0.53:53 dolu olsa da kurulum geçer
  dinle resolved SOCK_DGRAM 127.0.0.53 53
  ip=$(lab_ip)
  once=$(ozet)
  krun pihole_onizle -e kurulum_yazilim=redis -e kurulum_mod=native -e kurulum_dis_erisim=true
  [ "$status" -eq 0 ]
  [[ "$(result)" == "SSHPOCKET_RESULT utility.pihole_onizle yazilim=pihole mod=docker surum=2026.11.0 port=8081 "* ]] || false
  [ "$(ozet)" = "$once" ]
  [ "$(yazilmadi)" = temiz ]
  r=$(lab sha256sum /etc/resolv.conf)
  krun pihole_kur -e kurulum_yazilim=redis -e kurulum_mod=native -e kurulum_dis_erisim=true
  [ "$status" -eq 0 ]
  [[ "$(result)" == "SSHPOCKET_RESULT utility.pihole_kur yazilim=pihole mod=docker surum=2026.11.0 port=8081 "*" gizli=1" ]] || false
  [[ "$output" == *"Pi-hole DNS $ip:53"* && "$output" == *"sudo cat /srv/homelab/pihole/yonetici-parolasi"* ]] || false
  [[ "$output" == *"sabit tanımlı görünüyor"* && "$output" != *"BİLGİ Pi-hole'un adresi DHCP"* ]] || false
  [ "$(lab sha256sum /etc/resolv.conf)" = "$r" ]
  [ "$(dinleyen53)" = "tcp $ip:53 udp $ip:53" ]
  [ "$(yayin)" = "53/tcp -> $ip:53 53/udp -> $ip:53 80/tcp -> $ip:8081" ]
  [ "$(lab docker inspect -f '{{.Config.Image}} {{.State.Health.Status}} {{len .HostConfig.CapAdd}}' kurulum-pihole)" = "pihole/pihole:2026.11.0 healthy 0" ]
  [ "$(ftl dhcp.active)" = false ]
  [ "$(ftl ntp.ipv4.active) $(ftl ntp.ipv6.active) $(ftl ntp.sync.active)" = "false false false" ]
  [ "$(ftl dns.listeningMode)" = ALL ]
  run lab sh -c 'ss -lnuH "sport = :123" | wc -l; ss -lnuH "sport = :67" | wc -l; stat -c "%a %U %s" /srv/homelab/pihole/yonetici-parolasi; grep -c "^PIHOLE_" /srv/homelab/.env'
  [ "${lines[0]}" = 0 ] && [ "${lines[1]}" = 0 ] && [ "${lines[2]}" = "600 root 32" ] && [ "${lines[3]}" = 0 ]
  run lab sh -c 'docker logs kurulum-pihole 2>&1 | grep -c "from file"; docker logs kurulum-pihole 2>&1 | grep -ci "random password"'
  [ "${lines[0]}" -ge 1 ] && [ "${lines[1]}" = 0 ]
  disaridan 53
  disaridan 8081
}

@test "parola uygulanmış: arayüz oturumsuz istekte giriş ister" {
  run lab sh -c "curl -s -m 10 http://$(lab_ip):8081/api/auth"
  echo "# auth: $output" >&3
  python3 -c 'import json,sys; s=json.loads(sys.argv[1])["session"]; assert s["valid"] is False, s' "$output"
  run lab sh -c 'grep -cE "^ *pwhash = \"[^\"]+\"" /srv/homelab/pihole/data/pihole.toml'
  [ "$output" = 1 ]
}

@test "ad çözümü: yerel alanın her adı sunucuya çözülür (UDP ve TCP, dışarıdan ve içeriden); AAAA boş; dış ad çözülür" {
  ip=$(lab_ip)
  for a in lab.home.arpa npm.lab.home.arpa x.y.lab.home.arpa; do
    [ "$(dns dis "$a")" = "rcode=0 an=$ip" ] || { echo "$a: $(dns dis "$a")" >&2; return 1; }
  done
  [ "$(dns dis npm.lab.home.arpa A tcp)" = "rcode=0 an=$ip" ]
  [ "$(dns ic npm.lab.home.arpa)" = "rcode=0 an=$ip" ]
  [ "$(dns dis npm.lab.home.arpa AAAA)" = "rcode=0 an=-" ]
  run dns dis example.com
  echo "# example.com: $output" >&3
  [[ "$output" == "rcode=0 an="[0-9]* ]] || false
  [ "$(dns dis baska.home.arpa)" != "rcode=0 an=$ip" ]
}

@test "ikinci pihole_kur ve önizleme: changed=0, konteyner yeniden yaratılmaz, parola aynı" {
  once=$(kimlik); p=$(parola_ozeti)
  krun pihole_kur
  [ "$status" -eq 0 ]
  [ "$(recap_changed)" = 0 ]
  [ "$(anahtar degisen)" = 0 ]
  [[ "$(result)" == *" gizli=0" ]] || false
  krun pihole_onizle
  [ "$(anahtar degisen)" = 0 ]
  [ "$(kimlik)" = "$once" ]
  [ "$(parola_ozeti)" = "$p" ]
}

@test "pihole_durum ve genel özet; 53 başka uygulamaya verilmez; durmuşken bilinmeyenler unknown" {
  ip=$(lab_ip)
  beklenen_durum evet 8081 2026.11.0 "$ip:53" "$ip:8081" agdan lab.home.arpa "$ip" 1.1.1.1+9.9.9.9 sabit atlanir
  krun kurulum_durum
  [ "$(anahtar pihole_kurulu)" = evet ]
  [ "$(anahtar kurulu) $(anahtar portlar)" = "docker:native yok" ]
  lab docker stop kurulum-pihole >/dev/null
  beklenen_durum durmus unknown 2026.11.0 unknown unknown unknown lab.home.arpa "$ip" 1.1.1.1+9.9.9.9 sabit unknown
  once=$(ozet)
  krun redis_kur -e kurulum_redis_mod=docker -e kurulum_redis_erisim=sunucu -e kurulum_redis_port=53
  [ "$status" -ne 0 ]
  [[ "$output" == *"53 portu pihole uygulamasına verilmiş"* ]] || false
  [ "$(ozet)" = "$once" ]
  krun pihole_kur
  [ "$status" -eq 0 ]
  [ "$(lab docker inspect -f '{{.State.Running}}' kurulum-pihole)" = true ]
}

@test "DHCP adresi: önizleme ve okuma bilgi verir (uyarı değil), kurulum durmaz; sabit adrese dönünce bilgi kalkar" {
  ip=$(lab_ip)
  onek=$(lab sh -c "ip -4 -o addr show eth0 | awk '{print \$4}' | head -n1")
  lab ip addr change "$onek" dev eth0 valid_lft 3600 preferred_lft 3600
  krun pihole_onizle
  a=$status; b=$output
  krun pihole_durum
  c=$(anahtar pihole_ip); d=$output
  lab ip addr change "$onek" dev eth0 valid_lft forever preferred_lft forever
  [ "$a" -eq 0 ]
  [[ "$b" == *"BİLGİ: $ip adresi DHCP ile alınmış görünüyor"* && "$b" == *"rezervasyonlu"* ]] || false
  [ "$c" = dhcp ]
  [[ "$d" == *"BİLGİ Pi-hole'un adresi DHCP"* ]] || false
  krun pihole_durum
  [ "$(anahtar pihole_ip)" = sabit ]
}

@test "arayüz ic ve sunucu: 53 yerinde; ic'te yayın yok ve ortak ağdan adıyla erişilir; dolu port reddedilir" {
  ip=$(lab_ip)
  krun pihole_kur -e kurulum_pihole_arayuz=ic
  [ "$status" -eq 0 ]
  [ "$(yayin)" = "53/tcp -> $ip:53 53/udp -> $ip:53" ]
  run disaridan 8081
  [ "$status" -ne 0 ]
  run lab docker run --rm --network kurulum --entrypoint curl pihole/pihole:2026.11.0 -s -o /dev/null -m 10 -w '%{http_code}' http://kurulum-pihole/admin/login
  [ "$output" = 200 ]
  beklenen_durum evet ic 2026.11.0 "$ip:53" kurulum-pihole:80 ic lab.home.arpa "$ip" 1.1.1.1+9.9.9.9 sabit atlanir
  [ "$(dns dis a.lab.home.arpa)" = "rcode=0 an=$ip" ]
  dinle web SOCK_STREAM 0.0.0.0 8090
  once=$(ozet)
  krun pihole_kur -e kurulum_pihole_arayuz=sunucu -e kurulum_pihole_arayuz_port=8090
  dinlemeyi_birak web
  [ "$status" -ne 0 ]
  [[ "$output" == *"8090 portunu sunucuda başka bir süreç dinliyor"* ]] || false
  [ "$(ozet)" = "$once" ]
  krun pihole_kur -e kurulum_pihole_arayuz=sunucu -e kurulum_pihole_arayuz_port=8090
  [ "$status" -eq 0 ]
  [ "$(yayin)" = "53/tcp -> $ip:53 53/udp -> $ip:53 80/tcp -> 127.0.0.1:8090" ]
  run disaridan 8090
  [ "$status" -ne 0 ]
  beklenen_durum evet 8090 2026.11.0 "$ip:53" 127.0.0.1:8090 sunucu lab.home.arpa "$ip" 1.1.1.1+9.9.9.9 sabit atlanir
  krun pihole_kur
  [ "$(yayin)" = "53/tcp -> $ip:53 53/udp -> $ip:53 80/tcp -> $ip:8081" ]
}

@test "yerel alan, hedef ve üst DNS değişir; yok ile kapanır; parola aynı kalır" {
  ip=$(lab_ip); p=$(parola_ozeti)
  krun pihole_kur -e kurulum_pihole_alan=ev.test -e kurulum_pihole_alan_hedef=10.1.2.3 -e '{"kurulum_pihole_ust_dns":["9.9.9.9"]}'
  [ "$status" -eq 0 ]
  [ "$(dns dis a.ev.test)" = "rcode=0 an=10.1.2.3" ]
  [ "$(dns dis a.lab.home.arpa)" != "rcode=0 an=$ip" ]
  beklenen_durum evet 8081 2026.11.0 "$ip:53" "$ip:8081" agdan ev.test 10.1.2.3 9.9.9.9 sabit atlanir
  run dns dis example.com
  [[ "$output" == "rcode=0 an="[0-9]* ]] || false
  krun pihole_kur -e kurulum_pihole_alan=yok
  [ "$status" -eq 0 ]
  [ "$(dns dis a.ev.test)" != "rcode=0 an=10.1.2.3" ]
  [ "$(dns dis a.lab.home.arpa)" != "rcode=0 an=$ip" ]
  beklenen_durum evet 8081 2026.11.0 "$ip:53" "$ip:8081" agdan yok yok 1.1.1.1+9.9.9.9 sabit atlanir
  krun pihole_kur
  [ "$(dns dis a.lab.home.arpa)" = "rcode=0 an=$ip" ]
  [ "$(parola_ozeti)" = "$p" ]
}

@test "kurulu Pi-hole'da genel IPv4 belirirse pihole_kur durur ve hiçbir şeyi değiştirmez" {
  once=$(kimlik; ozet)
  lab ip addr add 11.22.33.44/32 dev eth0
  krun pihole_kur
  lab ip addr del 11.22.33.44/32 dev eth0
  [ "$status" -ne 0 ]
  [[ "$output" == *"genel IPv4 adresi var"* ]] || false
  [ "$(kimlik; ozet)" = "$once" ]
}

@test "pihole_yukselt: kur sürümü sessizce değiştirmez; önce yedek, veri ve parola korunur, DNS çalışır" {
  # eski sürüm kullanıcı listesinde yok; yükseltme yolu LAB'da kataloğa geçici eklenerek denenir
  kat=$("${PYTHON:-python3}" -c 'import json, sys, yaml; d = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))["kurulum_katalog"]; d["pihole"]["surumler"] = ["2026.10.1", "2026.11.0"]; print(json.dumps({"kurulum_katalog": d}))' "$BATS_TEST_DIRNAME/../../roles/ortak/defaults/main.yml")
  krun pihole_kaldir
  [ "$status" -eq 0 ]
  lab sh -c 'rm -rf /srv/homelab/pihole/data'
  krun pihole_kur -e "$kat" -e kurulum_pihole_surum=2026.10.1
  [ "$status" -eq 0 ]
  [ "$(lab docker inspect -f '{{.Config.Image}}' kurulum-pihole)" = pihole/pihole:2026.10.1 ]
  lab sh -c 'echo iz > /srv/homelab/pihole/data/lab-iz'
  once=$(kimlik); p=$(parola_ozeti)
  krun pihole_kur
  [ "$status" -ne 0 ]
  [[ "$output" == *"pihole_yukselt"* ]] || false
  [ "$(kimlik)" = "$once" ]
  krun pihole_yukselt
  [ "$status" -eq 0 ]
  [[ "$(result)" == "SSHPOCKET_RESULT utility.pihole_yukselt yazilim=pihole mod=docker surum=2026.11.0 "* ]] || false
  [ "$(lab docker inspect -f '{{.Config.Image}} {{.State.Health.Status}}' kurulum-pihole)" = "pihole/pihole:2026.11.0 healthy" ]
  run lab sh -c 'd=$(ls -d /srv/homelab/pihole/yedek/*/ | head -n1); stat -c %a "$d"; test -f "$d/data/lab-iz" && test -s "$d/data/pihole.toml" && cmp -s "$d/yonetici-parolasi" /srv/homelab/pihole/yonetici-parolasi && grep -q 2026.10.1 "$d/compose.yml" && echo yedek-tamam'
  [ "${lines[0]}" = 700 ] && [ "${lines[1]}" = yedek-tamam ]
  [ "$(lab cat /srv/homelab/pihole/data/lab-iz)" = iz ]
  [ "$(parola_ozeti)" = "$p" ]
  [ "$(dns dis a.lab.home.arpa)" = "rcode=0 an=$(lab_ip)" ]
  krun pihole_kur
  [ "$(recap_changed)" = 0 ]
}

@test "kaldırma: önizleme ağ uyarısı verir ve yazmaz; veri ve parola kalır, 53 boşalır; yeniden kurulum aynı parola" {
  ip=$(lab_ip); p=$(parola_ozeti); once=$(ozet); r=$(lab sha256sum /etc/resolv.conf)
  krun pihole_kaldir_onizle
  [ "$status" -eq 0 ]
  [[ "$output" == *"AĞDA AD ÇÖZÜMÜ DURUR"* && "$output" == *"yonetici-parolasi"* && "$output" == *"KALACAK"* ]] || false
  [ "$(ozet)" = "$once" ]
  krun pihole_kaldir -e kurulum_yazilim=docker
  [ "$status" -eq 0 ]
  [ "$(dinleyen53)" = "" ]
  [ "$(dns dis a.lab.home.arpa)" = yanit-yok ]
  run lab sh -c '! docker ps -a --format "{{.Names}}" | grep -qx kurulum-pihole && test -f /srv/homelab/pihole/data/lab-iz && echo kaldi'
  [ "$output" = kaldi ]
  [ "$(parola_ozeti)" = "$p" ]
  [ "$(lab sha256sum /etc/resolv.conf)" = "$r" ]
  beklenen_durum hayir yok yok yok yok yok yok yok yok yok gerekmez
  krun pihole_kaldir
  [ "$(recap_changed)" = 0 ]
  krun pihole_kur
  [ "$status" -eq 0 ]
  [ "$(parola_ozeti)" = "$p" ]
  [ "$(dns dis a.lab.home.arpa)" = "rcode=0 an=$ip" ]
}

@test "PAROLA SIZMIYOR (çıktı, ayrıntılı çıktı, fark, docker günlüğü ve ayarı, Pi-hole dosyaları) ve TEMİZ ÇIKTI" {
  # parolanın YENİDEN ÜRETİLDİĞİ yol da ayrıntılı çıktıyla koşar
  lab rm /srv/homelab/pihole/yonetici-parolasi
  krun pihole_onizle -v
  [ "$(anahtar degisen)" != 0 ]
  lab sh -c 'test ! -e /srv/homelab/pihole/yonetici-parolasi'
  krun pihole_kur -v --diff
  [ "$status" -eq 0 ]
  [[ "$(result)" == *" gizli=1" ]] || false
  lab docker restart kurulum-pihole >/dev/null
  sleep 20
  krun pihole_durum -v
  krun pihole_kaldir_onizle -v
  pw=$(lab cat /srv/homelab/pihole/yonetici-parolasi)
  [ "${#pw}" = 32 ]
  run grep -cF -- "$pw" "$BATS_FILE_TMPDIR/hepsi.log"
  [ "$output" = 0 ]
  run bash -c "docker exec kurulum-lab sh -c 'docker logs kurulum-pihole 2>&1; docker inspect kurulum-pihole; cat /srv/homelab/pihole/compose.yml; docker exec kurulum-pihole sh -c \"cat /var/log/pihole/* /etc/pihole/pihole.toml 2>/dev/null\"; true' | grep -cF -- '$pw'"
  [ "$output" = 0 ]
  run beklenmeyen_uyarilar "$BATS_FILE_TMPDIR/hepsi.log"
  echo "$output" >&3
  [ "$status" -eq 1 ]
}
