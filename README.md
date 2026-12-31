# utility

[sshpocket](https://github.com/syhgorath/sshpocket) paketi (kimlik `utility`; repo adı şimdilik `kurulum`): iki iş bir arada.
1. **Sunucu ayarları:** saat dilimi, sistem dili (`LANG`) ve **NTP** (chrony) menüden, önizleyerek, yedekleyerek ve onayla. Ayrıntı: [docs/saat-dil-ntp.md](docs/saat-dil-ntp.md) (eski `utility` v0.1.2 belgesi) ve aşağıdaki NTP bölümü.
2. **Kurulum merkezi:** **Docker taban kurulumu, nginx, MariaDB ve Redis** (her biri **native** ya da **Docker** modunda) ile **[Nginx Proxy Manager](#nginx-proxy-manager)**, **[Redis Insight](#redis-insight)** ve **[Pi-hole](#pi-hole)** (son üçü yalnız Docker), önizleyerek, sürümü sabitleyerek ve **veriyi silmeden**.

> **Durum: v0.3.0 (Pi-hole, Redis Insight, Nginx Proxy Manager, uygulama başına okuma ve kaldırma; KeyLab 4.0.17+ gerekir. 0.2.1 ayrı yayımlanmadı, bu sürümle gelir: `ntp_durum` kaynak listesini ve `release-publish.sh` düzeltmesini ekler).** Eski `utility` paketi (v0.1.2) bu pakete taşındı. Kimlik `utility` olduğundan sonuç satırı öneki `utility.*` oldu (kurulum eylemleri artık `utility.kur` vb.). **Denenmedi (gerçek VM):** birleştirilmiş paket, `ntp_durum`/`ntp_ayarla`, chrony ile `systemd-timesyncd` birlikte etkinken davranış, `utility/durum` anahtar uyumunun sshpocket tarafında. Kurulum eylemleri için v0.1.0 notları geçerli: LAB tam, gerçek VM turu kısmen; V01–V05 düzeltmeleri ve hardening'li tur gerçek VM'de doğrulanmadı. Utility eylemleri v0.1.2'de Ubuntu 26.04 ve Debian 13.7'de gerçek VM'de denendi ([docs/saat-dil-ntp.md](docs/saat-dil-ntp.md)).

## Profiller
| Profil | Durum | Not |
|---|---|---|
| `ubuntu-26.04` | supported | Sunucu ayarları (utility eylemleri): LAB ve gerçek VM. Kurulum eylemleri: LAB'da (arm64 konteyner) ve **kısmen gerçek VM'de** (amd64, ubuntutest, doğrudan playbook, hardening'siz); VM turu sürüyor |
| `debian-13` | supported | **Yalnızca sunucu ayarları (utility eylemleri)**, Debian 13.7'de tek gerçek VM'de denendi. **Kurulum eylemleri (kur/yukselt/kaldir/kurulum_*) Debian 13'te DENENMEDİ**: `kurulum_planned_os` gereği ön kontrol "planned" der ve durur (aşağıdaki not) |

Proxmox VE bilerek reddedilir (`/usr/bin/pveversion` ya da `/etc/pve` varsa `--check` dahil durur); Raspberry Pi kapsam dışı.

## Eylemler
Sunucu ayarları (eski `utility`; eylem adları, anahtarlar ve davranış **değişmedi**):
| Eylem | Etki | Onay | Ne yapar |
|---|---|---|---|
| `durum` | salt okunur, sudo yok | – | `timezone=… locale=… ntp_servis=… ntp_senkron=… offset_ms=… kaynak_sayisi=… sapma_ms=… secili_kaynak=… saat_sapma_kontrolcuye_gore_sn=…`. **sshpocket'in sunucu ekleme sihirbazı ve bağlantı testi bunu çağırır**: anahtar adları korunur, yalnızca eklenebilir |
| `preview` | salt okunur (`--check --diff`) | – | Saat dilimi/locale/NTP planı: `degisen=<N> plan=…` |
| `apply` | `installs-package`, `changes-config` | `yes-no`, `preview` ön koşul | Önce yedek, sonra saat dilimi + locale + NTP + saat adımlama |
| `geri_yukle` | `changes-config` | `yes-no` | Yedekten dosyaları geri yazar |
| `ntp_durum` | salt okunur, sudo yok | – | **Yeni.** `durum`un NTP kısmının ayrıntılısı: `hizmetler=` (etkin zaman hizmetleri: chrony, systemd-timesyncd, ntp, ntpsec, ntpd-rs; yoksa `yok`), `ntp_kaynak_1..8=` (utility.sources'taki gerçek host adları; yalnız host, kullanılmayan anahtar yazılmaz), `yonetilen_kaynak=` (utility.sources satırı sayısı), `proxmox=evet\|hayir` |
| `ntp_ayarla` | `installs-package`, `changes-config` | `yes-no`, `preview` ön koşul | **Yeni.** Yalnızca NTP: chrony kurar, `utility_ntp_servers` kaynaklarını drop-in'e yazar, gerekirse tek seferlik saat adımlar; **saat dilimi ve locale'a dokunmaz**. Yedek alır (`geri_yukle` geri alır). Proxmox'ta `--check` dahil reddedilir |

Kurulum merkezi (eski `kurulum`; **eylem adları değişti**: sonuç öneki `utility.*`, `durum`/`preview` kurulum karşılıkları yeniden adlandırıldı):
| Eylem | Etki | Onay | Ne yapar |
|---|---|---|---|
| `kurulum_durum` | salt okunur | – | **Genel özet** (eski `kurulum/durum`): `ana_durum=… docker=… kurulu=… portlar=…`, her uygulama için `<uyg>_kurulu=evet\|durmus\|hayir\|unknown` (`nginx`, `mariadb`, `redis`, `proxy`, `redisui`, `pihole`, `docker`) ve `docker_servis=evet\|durmus\|yok\|unknown`. Mod, port, sürüm ve erişim uygulamanın kendi okumasındadır. `kurulu`/`portlar` için [sonuç satırı sınırı](#sonuç-satırı-sınırı) |
| `docker_durum` | salt okunur, **sudo yok** | – | Yalnız Docker tabanı: `docker_kurulu=evet\|durmus\|hayir\|unknown docker_servis=evet\|durmus\|yok\|unknown docker=yok\|resmi\|dagitim\|snap\|diger` (snap/paket dışı Docker'da ilk ikisi `unknown`) |
| `nginx_durum` / `mariadb_durum` / `redis_durum` | salt okunur | – | Yalnız o uygulama, **sunucudan** okunur: `ana_durum=… <uyg>_kurulu=evet\|durmus\|hayir\|unknown <uyg>_mod=… <uyg>_port=<N>\|ic <uyg>_surum=<etiket>\|dagitim <uyg>_erisim=ic\|sunucu\|agdan` (kurulu değilken `yok`, okunamazsa `unknown`), `<uyg>_duvar=…` ve `<uyg>_duvar_engel=evet\|hayir\|unknown` ([güvenlik duvarı bilgisi](#güvenlik-duvarı-bilgisi)) |
| `proxy_durum` | salt okunur | – | Yalnız Nginx Proxy Manager: `ana_durum=… proxy_kurulu=… proxy_mod=docker proxy_port=80 proxy_surum=<etiket> proxy_yonetim=agdan\|sunucu proxy_adres=<adres>:81 proxy_duvar=atlanir\|gerekmez` (kurulu değilken `yok`, okunamazsa `unknown`) |
| `redisui_durum` | salt okunur | – | Yalnız Redis Insight: `ana_durum=… redisui_kurulu=… redisui_mod=docker redisui_port=<N>\|ic redisui_surum=<etiket> redisui_erisim=ic\|sunucu redisui_hedef=kurulum-redisui:5540` (kurulu değilken `yok`, okunamazsa `unknown`) |
| `pihole_durum` | salt okunur | – | Yalnız Pi-hole: `ana_durum=… pihole_kurulu=… pihole_mod=docker pihole_port=<N>\|ic pihole_surum=<etiket> pihole_dns=<ip>:53 pihole_adres=<ip>:<port>\|kurulum-pihole:80 pihole_arayuz=agdan\|ic\|sunucu pihole_alan=<alan>\|yok pihole_hedef=<ip>\|yok pihole_ust_dns=<adres+adres> pihole_ip=sabit\|dhcp\|unknown pihole_duvar=atlanir\|gerekmez` (kurulu değilken `yok`, okunamazsa `unknown`) |
| `kurulum_onizle` | salt okunur (`--check --diff`) | – | `kur`'un aynı görevleri `--check` ile; `degisen=<N> yukseltme=evet\|hayir` (eski `kurulum/preview`; `kur`/`yukselt`/`kaldir` bunu ön koşul ister) |
| `kur` | `installs-package`, `changes-config` | `yes-no`, `kurulum_onizle` ön koşul | Seçili yazılımı kurar. İkinci çalıştırma `changed=0`. **Sürümü sessizce değiştirmez** |
| `yukselt` | + `destructive` | `type-server-name`, `kurulum_onizle` ön koşul | Yalnızca **docker** modunda, daha **yeni** sürüme; önce döküm/yedek. **Geri düşürme yok** |
| `kaldir` | `changes-config` | `yes-no`, `kurulum_onizle` ön koşul | Servisi durdurur/kaldırır; **veriye dokunmaz** |
| `<uyg>_kaldir_onizle` (`nginx`, `mariadb`, `redis`, `proxy`, `redisui`, `pihole`) | salt okunur (`--check --diff`) | – | O uygulamada neyin kaldırılacağını ve neyin **kalacağını** yazar: `yazilim=… kuruluydu=evet\|hayir mod=… surum=… degisen=<N>` |
| `<uyg>_kaldir` | `changes-config` | `yes-no`, `<uyg>_kaldir_onizle` ön koşul | Yalnız o uygulamayı kaldırır (`kurulum_yazilim` etkisiz); **veri, `.env`, sertifika ve anahtar kalır** ([kaldırma](#yükseltme-kaldırma-ve-geri-alma-kapsamı-dürüstçe)). Docker tabanı için yoktur |
| `nginx_onizle` | salt okunur (`--check --diff`) | – | `kurulum_onizle`'nin nginx'e **sabitlenmiş** hali (`kurulum_yazilim` etkisiz) |
| `nginx_kur` | `installs-package`, `changes-config` | `yes-no`, `nginx_onizle` ön koşul | nginx'i kurar ya da port/erişimi uygular. Kurulu nginx'in **modu korunur** (`kurulum_mod` yalnız yeni kurulumda); sürüm değiştirmez |
| `nginx_yukselt` | + `destructive` | `type-server-name`, `nginx_onizle` ön koşul | Docker modunda kurulu nginx'i daha yeni sürüme yükseltir |
| `proxy_onizle` / `proxy_kur` / `proxy_yukselt` | `nginx_*` ile aynı | aynı | [Nginx Proxy Manager](#nginx-proxy-manager)'a sabit; yalnız Docker; 80, 443 ve 81 boş olmalı |
| `redisui_onizle` / `redisui_kur` / `redisui_yukselt` | `nginx_*` ile aynı | aynı | [Redis Insight](#redis-insight)'a sabit; yalnız Docker; bu paketin Docker Redis'i gerekir |
| `pihole_onizle` / `pihole_kur` / `pihole_yukselt` | `nginx_*` ile aynı | aynı | [Pi-hole](#pi-hole)'a sabit; yalnız Docker; genel IPv4 varsa ya da 53 doluysa durur |
| `docker_onizle` / `docker_kur` | `kurulum_onizle` / `kur` gibi | `docker_kur`: `yes-no`, `docker_onizle` ön koşul | Docker tabana sabit; Docker yoksa kurar, kuruluysa dokunmaz |
| `docker_yukselt` | `changes-config` | `yes-no` | **Her zaman reddeder** (Docker taban yükseltmesi desteklenmez); hiçbir şey değiştirmez |
| `mariadb_onizle` / `mariadb_kur` / `mariadb_yukselt`, `redis_onizle` / `redis_kur` / `redis_yukselt` | `nginx_*` ile aynı | aynı | Uygulamaya sabit; kurulu mod korunur; `*_yukselt` yalnız docker modunda (önce döküm/veri kopyası) |

Kurulum çıktısı tek satırdır: `SSHPOCKET_RESULT utility.<eylem> yazilim=… mod=… surum=… port=… degisen=… yukseltme=… gizli=<üretilen parola sayısı>`. Parola değeri hiçbir satıra yazılmaz. **Envanter grubu `utility`** (eski kurulum grubu `kurulum` idi).

**Ayar kartları (v0.2.1):** `component.json`'daki üst düzey `settings` alanı NTP sunucuları, saat adımlama, kontrol makinesinden saat, saat dilimi ve LANG için KeyLab'a kart tanımı verir (hangi değişken, hangi eylemle uygulanır, gerçek değer hangi durum anahtarından okunur). Ayarlar `setting_cards`'taki iki karta ayrılır: **Saat (NTP)** (üç NTP/saat ayarı) ve **Sistem** (saat dilimi, LANG). Saat kartı `ntp_durum`'dan bir sağlık özeti gösterir: uyarı yalnız senkron, sapma (1000 ms) ve kontrol makinesine farktan (300 sn) gelir; chrony ve seçili kaynak yalnız bilgidir. Paketin davranışını değiştirmez; kartları desteklemeyen KeyLab sürümleri bu alanları yok sayar. Boş NTP listesi sunucudaki `utility.sources`'a dokunmaz.

**Uygulama kartları (KeyLab docker, nginx, mariadb, redis, proxy, redisui, pihole):** her kartın özeti ve ayarlarının sunucudaki değeri kartın kendi okumasından (`<uyg>_durum`) gelir. `nginx_*`, `mariadb_*`, `redis_*` eylemleri değer verilmeyen değişkeni **varsayılanına** döndürür (ör. port 8080'e); kurulu uygulamada port ya da erişim değişecekse çıktıda `DEĞİŞECEK` satırı görünür. Uygulama başına mod `kurulum_<yz>_mod` (`otomatik` = `kurulum_mod`; kurulu uygulamanın modu değiştirilemez). Durum anahtarları sunucudan okunur (docker inspect ya da systemd + `ss` + `dpkg`); yalnız "bu paket yönetiyor mu" ve mod, sunucudaki kayıttan gelir. Port ve erişim yalnız uygulama çalışırken bilinir (değilse `unknown`), yalnız iç ağda `<uyg>_port=ic`. Native modda `<uyg>_surum=dagitim` (paket sürümü yalnız ekran çıktısında; `kurulum_<yz>_surum` native'de etkisizdir). Native servislerde `kur` istenen adres ve portun gerçekten dinlendiğini doğrular.

### Sonuç satırı sınırı
Sonuç satırındaki her değer **en çok 64 karakterdir**; uzun değer **uyarısız kesilir**. `kurulum_durum`'un `kurulu` (`<uyg>:<mod>`, `+` ile) ve `portlar` (`<uyg>:<port>`) listeleri uygulama sayısıyla uzar: bu listelere giren dört kimlikle (docker, nginx, mariadb, redis) `kurulu` en çok 54, `portlar` en çok 37 karakterdir. **`proxy`, `redisui` ve `pihole` bu iki listeye girmez** (`kurulum_ozet_disi`); onlar için `<uyg>_kurulu` ve kendi okumaları kullanılır. Küratörlü listeye uygulama eklenip en uzun hali 64'ü aşarsa `scripts/check-consistency.py` (CI) **düşer**; o zaman listenin biçimi değiştirilmelidir. Güvenilir kaynak uygulama başına anahtarlardır (`<uyg>_kurulu`, `<uyg>_port`). Bir eylem en çok 20 anahtar bildirir; yeni uygulamanın ayrıntıları kendi `<uyg>_durum` eylemine yazılır.

### NTP eylemleri (v0.2.0)
- **Tek sahip:** yalnızca chrony yazılır (`/etc/chrony/sources.d/utility.sources`, `chrony.conf`'a dokunulmaz). `systemd-timesyncd`/`ntp`/`ntpsec` **kapatılmaz**: biri chrony ile birlikte etkinse `ntp_durum` bunu `hizmetler=a+b` ile gösterir, karar sizindir. Debian 13'te chrony kurulumu timesyncd'yi paket çakışmasıyla kaldırmıştı (v0.1.2 VM turu); Ubuntu 26.04'te birlikte davranışı **denenmedi**.
- **Değişkenler:** mevcut `utility_ntp_servers`, `utility_ntp_makestep`, `utility_ntp_clock_from_controller` (yeni değişken yok).
- **Proxmox VE:** `ntp_ayarla` (ve diğer yazan eylemler) `/usr/bin/pveversion` ya da `/etc/pve` varsa **`--check` dahil reddedilir** ve hiçbir şey değişmez: Proxmox kümelerinde (corosync) saat ayarı kritiktir, bu pakette yok. `ntp_durum` yalnız okur ve `proxmox=evet` der. Proxmox bu sürümde kapsam dışıdır.
- `ntp_ayarla` için `preview` ön koşuldur; `preview` tüm planı (saat dilimi, locale, NTP) gösterir, `ntp_ayarla` yalnız NTP kısmını uygular.

## Değişkenler (bugünkü sshpocket ile çalışır; katalog/form sshpocket tarafında sonra gelir)
Sunucu ayarları değişkenleri (`utility_timezone`, `utility_locale`, `utility_ntp_servers`, `utility_ntp_clock_from_controller`, `utility_ntp_makestep`, `utility_backup`, `utility_restore_from`): tür, varsayılan ve anlamları [docs/saat-dil-ntp.md](docs/saat-dil-ntp.md) içinde.

Kurulum değişkenleri:
| Değişken | Tür | Varsayılan | Anlamı |
|---|---|---|---|
| `kurulum_yazilim` | enum | `docker` | `docker` (taban) · `nginx` · `mariadb` · `redis` · `proxy` · `redisui` · `pihole` (son üçü yalnız Docker). Eylemler seçili yazılım için çalışır |
| `kurulum_<yz>_mod` | enum | `otomatik` | `otomatik` (= `kurulum_mod`) · `native` · `docker`; kurulu uygulamada değiştirilemez |
| `kurulum_mod` | enum | `native` | `native` (apt) · `docker`. `docker` yazılımı için yok sayılır. Bir yazılım için **tek mod** |
| `kurulum_ana_klasor` | path | `/srv/homelab` | Docker uygulamalarının klasörü; sunucu başına bir kez (aşağıda) |
| `kurulum_docker_kaynak` | enum | `resmi` | `resmi` (download.docker.com) · `dagitim` (docker.io) |
| `kurulum_dis_erisim` | bool | `false` | Eski genel seçim, yalnız erişim `otomatik` iken: `false` = `127.0.0.1`; `true` = `0.0.0.0` (**uyarı çıkar**, ufw'ye yazılmaz) |
| `kurulum_<yz>_erisim` | enum | `otomatik` | `ic` (yalnız iç ağ, port yok; yalnız docker) · `sunucu` (`127.0.0.1`) · `agdan` (`0.0.0.0`). `otomatik`: docker'da iç ağdaki uygulama orada kalır; diğerlerinde `kurulum_dis_erisim=true` ise `agdan`, `false` (varsayılan) ise yeni docker mariadb/redis `ic`, ötekiler `sunucu` (**dışarı açık uygulama `otomatik`'e çevrilirse kapanır**) |
| `kurulum_proxy_yonetim` | enum | `otomatik` | Nginx Proxy Manager yönetim ekranı (81): `otomatik` ([genel adres varsa `sunucu`](#yönetim-ekranının-yayını-otomatik)) · `agdan` (`0.0.0.0`) · `sunucu` (`127.0.0.1`). 80/443 her zaman ağa açık |
| `kurulum_proxy_surum` | enum | 2.17.1 | `2.17.0` · `2.17.1` (**latest yok**) |
| `kurulum_redisui_erisim` | enum | `ic` | Redis Insight: `ic` (port yok) · `sunucu` (`127.0.0.1:5540`). Ağa açma seçeneği yok |
| `kurulum_redisui_surum` | enum | 3.10.2 | `3.10.1` · `3.10.2` (**latest yok**) |
| `kurulum_pihole_arayuz` | enum | `agdan` | Pi-hole web arayüzü: `agdan` (yalnız yerel IPv4) · `ic` · `sunucu` |
| `kurulum_pihole_arayuz_port` | int | 8081 | Arayüz portu (53, 80, 443 olamaz) |
| `kurulum_pihole_alan` | string | `lab.home.arpa` | `*.<alan>` yerel adı; `yok`/boş = kapalı |
| `kurulum_pihole_alan_hedef` | string | `otomatik` | Yerel adların IPv4 hedefi (`otomatik` = bu sunucu) |
| `kurulum_pihole_ust_dns` | list | `1.1.1.1`, `9.9.9.9` | Üst çözümleyiciler (1-4) |
| `kurulum_pihole_surum` | enum | 2026.11.0 | Pi-hole imajı (**latest yok**) |
| `kurulum_docker_ag` | string | `kurulum` | Docker uygulamalarının ortak ağı; docker uygulaması kuruluyken değiştirilemez |
| `kurulum_<yz>_port` | int | 8080 / 3306 / 6379 | Sunucuya yayınlanan port |
| `kurulum_<yz>_surum` | enum | 1.30.6 / 11.4.13 / 7.4.12 | Küratörlü imaj sürümü (docker modu; **latest yok**) |
| `kurulum_<yz>_imaj_ozel` | string | boş | Listede olmayan sürüm: `nginx:1.31.8`. **Denenmemiştir**; `latest`/etiketsiz reddedilir |

Küratörlü sürümler (artan; paket sürümüyle gelir): nginx `1.30.6`, `1.31.8` · mariadb `10.11.19`, `11.4.13`, `11.8.9` · redis `7.2.17`, `7.4.12`, `8.2.11`, `8.4.8`. Parola/anahtar değişkeni **yoktur**.

## Nasıl çalışır (kısa)
- **Docker kontrolü:** kurulu değil → `kurulum_yazilim=docker` ile kurulur; apt'ten kurulu (docker-ce ya da docker.io) → **dokunulmaz**; snap/paket dışı → uyarı, dokunulmaz ve Docker modu çalışmaz. Kullanıcı `docker` grubuna **eklenmez** (root-eşdeğeri); komutlar sudo ile. `daemon.json` ve `/var/lib/docker` değişmez. Docker modu için Docker önceden kurulu olmalı (uygulama kurulumu Docker'ı kendiliğinden kurmaz).
- **Docker kaynağı:** varsayılan Docker'ın resmi apt deposu. Depo anahtarı pakette gelir (`roles/docker_taban/files/docker.asc`), parmak izi sabit (`9DC8 5822 9FC7 DD38 854A E2D8 8D81 803C 0EBF CD88`, testle denetlenir); ağdan anahtar indirilmez. Yedek yol `kurulum_docker_kaynak=dagitim`.
- **Ana klasör:** sunucuda `/etc/kurulum/ana` (yol) ve `<ana>/.kurulum` (JSON işaret: kurulu yazılımlar, mod, sürüm, port, veri yolu) **gerçek kaynaktır**. Yerel `kurulum_ana_klasor` farklıysa değiştiren eylemler **durur** ("ana klasör sunucuda X, yerelde Y"), sessiz düzeltme yok. Yol kuralları: mutlak, boşluk/özel karakter yok, `/ /etc /usr /var /srv …` kökleri ve `/var/lib/docker` altı yasak, tmpfs değil, dizin 0750 root. Sonradan taşıma v0.1'de yok.
- **Docker modu:** `<ana>/<yazılım>/compose.yml` şablondan, `docker compose config` ile doğrulanır; veri `<ana>/<yazılım>/data` (bind-mount; adlandırılmış volume ve `down -v` yok); ortak ağ `kurulum` (`kurulum_docker_ag`); yayın `kurulum_<yz>_erisim`'e göre (yeni mariadb/redis port yayınlamaz, nginx `127.0.0.1`). Konteyner adı `kurulum-<yazılım>`.
- **Gizli değerler:** `<ana>/<yazılım>/.env` (0600); parola **sunucuda** `/dev/urandom`'dan, yalnızca yoksa üretilir; `no_log`. `<ana>/.env` yalnızca gizli olmayan bağlantı anahtarlarını taşır (`NGINX_HOST`, `MARIADB_PORT`, `REDIS_HOST_PORT` …): native `127.0.0.1`, docker servis adı.
- **Native:** nginx (kendi sitesi `sites-available/kurulum`, dağıtım varsayılan **bağı** devre dışı, dosya silinmez), MariaDB (`99-kurulum.cnf`: bind/port; root `unix_socket`, parola yok), Redis (`redis.conf` satırları yedekli; parola `requirepass`). Veri dağıtım yerinde (`/var/lib/mysql`, `/var/lib/redis`, `/var/www/html`). Zaten kurulu ama kayıtsız paket varsa **durur**. Paketin kurulum betiği servisi varsayılan portta (80/3306/6379) kısaca başlatır; o port doluysa kurulum başlamadan durur.
- **Port çakışması:** `ss` + işaret dosyası; "3306 portu mariadb uygulamasına verilmiş, boş port önerisi: 3307".
- **Yeniden çalıştırmada toparlanma:** paket indeksi bayat/boşsa (`apt-cache policy` adayı yok) `kur` indeksi yeniler; yarım kalan koşudan sonra `kur`'u tekrar çalıştırmak yeterlidir.
- **Saat sapması:** sunucu saati kontrol makinesinden 1 saatten fazla farklıysa (`apt` "Release file ... is not valid yet" der) koşu başında net bir UYARI ve çözüm önerisi çıkar; koşu durmaz.
- **Eşzamanlılık:** sunucuda `/run/kurulum.lock` üzerinde `flock`; ikinci koşu durur. Tutucu süreç en geç 30 dk sonra kendiliğinden düşer.
- **SSH pipelining** (`ansible.cfg`, açık): modül sunucuya ayrı dosya olarak kopyalanmaz, ssh oturumunun girdisinden gönderilir (görev başına daha az gidiş geliş). Yeni bir sunucuda `sudo` ile geçici klasör isteyen ilk adımda **bir kez** `[WARNING]: Module remote_tmp /root/.ansible/tmp did not exist and was created with a mode of 0700 …` satırı görünür: **zararsızdır**, klasör oluşturulur ve sonraki koşularda uyarı çıkmaz. **Sınır:** sudoers'ta `Defaults requiretty` olan sunucuda `sudo` isteyen eylemler ilk görevde `sudo: sorry, you must have a tty to run sudo` hatasıyla durur (Debian/Ubuntu varsayılanında bu satır yoktur). Çözüm: sunucuda `sudo visudo` ile bağlanan kullanıcıya `Defaults:<kullanıcı> !requiretty` satırını ekleyin (ya da `Defaults requiretty` satırını kaldırın).

## Native ve Docker modu: farklar (gerçek VM'de görüldü)
- **Modlar arası veri taşıma YOKTUR.** Docker modunun verisi `<ana>/<yazılım>/data`, native modun verisi dağıtım yerindedir (`/var/lib/mysql`, `/var/lib/redis`). `kaldir` ile modu değiştirince eski modun verisi **kullanılmaz** (silinmez, orada durur); taşımayı kendiniz yaparsınız.
- **Sürümler aynı değildir:** native, dağıtım paketinin sürümünü verir (Ubuntu 26.04 VM'de nginx 1.28.3, MariaDB 11.8.6, Redis 8.0.5); docker modu küratörlü sabit etiketi (örn. Redis 7.4.12). Aynı yazılımın iki modu aynı sürümü vermez.
- **Ortak `.env` anahtarları aynı, değerleri moda göre değişir:** `NGINX_HOST`/`_PORT` docker modunda servis adı ve konteyner portu (`nginx`, `80`), native modda `127.0.0.1` ve yayınlanan port (`8080`). Yayınlanan port her iki modda `<YZ>_HOST_PORT`'tur (docker'da erişim `ic` ise bu satır yoktur). Mod değişince tüketicilerin bu değerleri yeniden okuması gerekir.
- **`kaldir` ortak `<ana>/.env`'deki o yazılımın bağlantı anahtarlarını siler** (`<YZ>_HOST`, `_PORT`, `_HOST_PORT`; sır değil); yeniden `kur` yazar. Gizli `<ana>/<yazılım>/.env` (parola) silinmez: yeniden kur ve mod değişimi aynı parolayı kullanır.

## Parolayı nasıl alırım
**KeyLab:** kurulu **MariaDB**, **Redis** ve **Pi-hole** kartlarında **Parolayı kopyala** düğmesi (yeni KeyLab gerekir; eski sürümler bu bildirimi tanımaz). KeyLab dosyayı sunucuda `sudo` ile okur ve parolayı yalnız bu bilgisayarın panosuna yazar. Paket parolayı hiçbir çıktıya yazmaz; kartta yalnız dosyanın yeri bildirilir (`setting_cards[].secret`).

**Sunucuda elle** (`<ana>` = `/etc/kurulum/ana` içindeki klasör, varsayılan `/srv/homelab`):

| Uygulama | Komut | Not |
|---|---|---|
| Redis | `sudo sed -n 's/^REDIS_PASSWORD=//p' <ana>/redis/.env` | Docker **ve** native (native'de `requirepass` aynı dosyadan yazılır) |
| MariaDB | `sudo sed -n 's/^MARIADB_ROOT_PASSWORD=//p' <ana>/mariadb/.env` | **Yalnız Docker** kurulumu. Native'de root parolasızdır: `sudo mariadb` |
| Pi-hole | `sudo cat <ana>/pihole/yonetici-parolasi` | Web arayüzü |

- MariaDB'yi Docker'dan kaldırıp **native** kurarsanız eski `.env` dosyası kalır (veri silinmez) ve düğmenin kopyaladığı parola native kurulumda **çalışmaz**.
- Parolayı veritabanının içinden değiştirirseniz dosya güncellenmez: kopyalanan eski paroladır.
- Redis Insight'ın kendi parolası yoktur; Nginx Proxy Manager hesabını arayüzde siz oluşturursunuz.

## Ağ erişimi, ufw ve linux-hardening
`kurulum` ufw'ye **yazmaz** (tek sahibi linux-hardening).
- **Docker'ın yayınladığı port ufw kurallarına TAKILMAZ** (LAB'da Docker 29.1.3 ve 29.10.1 ile doğrulandı: ufw "deny incoming" iken `0.0.0.0` yayınına uzaktan erişildi). `agdan` seçiliyse port ağdaki herkese açıktır; ufw kuralı eklemek kısıtlamaz. `DOCKER-USER` ile kısıtlama denenmedi.
- **Native** servis `agdan` ise çıktı, `servers/<ad>/linux-hardening.vars` içindeki `hardening_ufw_extra_allow_host` listesine eklenecek kuralı **önerir** (`from <yönetim ağı> to any port N proto tcp`, `any` değil). Ansible liste değişkenlerini birleştirmez, üzerine yazar: öneriyi mevcut listeye siz eklersiniz.
- **`ic` (yalnız iç ağ)** sunucudan yalıtım değildir: aynı ağdaki her konteyner (nginx'te parola yok) ve sunucunun kendisi (konteyner IP'siyle) erişir. Kurulu uygulamayı `ic` yapmak konteyneri yeniden yaratır; `127.0.0.1`'den bağlananlar kopar.
- `127.0.0.1` yayını Docker 28 öncesinde aynı yerel ağdaki makinelerden erişilebiliyordu (Docker belgesi; bu pakette denenmedi).
- Hardening'le birlikte kullanım **VM'de denenmedi**: `hardening_kernel_modules_disabled=true` Docker'ı bozar (kurulum sonra); `hardening_ufw_outgoing_deny` açıksa `apt` ve `docker pull` kapanır; `/tmp` noexec ve AppArmor'un MariaDB'ye etkisi doğrulanmadı.

### Güvenlik duvarı bilgisi
`nginx_durum`, `mariadb_durum` ve `redis_durum` uygulamanın portu için `<uyg>_duvar` bildirir; uygulama kartında **Güvenlik duvarı** olarak görünür. **Salt okunur:** ufw'ye ve iptables'a yazılmaz, port açılmaz.

| Değer | Anlamı |
|---|---|
| `acik` | ufw kurulu değil ya da kapalı, ya da porta herkesten izin var |
| `kisitli` | Porta yalnız bazı kaynaklardan, adreslerden ya da arayüzlerden izin var; ya da bazı kaynaklar reddediliyor. Sizin bilgisayarınız izinli ağda olmayabilir |
| `engelliyor` | **Native:** servis ağa açık dinliyor ama ufw porta dışarıdan izin vermiyor. Kartta uyarı (`<uyg>_duvar_engel=evet`) |
| `atlanir` | **Docker** portu ağa yayınlı: ufw bu porta uygulanmaz, ufw kuralı erişimi kısıtlamaz. Uyarı değildir |
| `gerekmez` | Port ağa açık değil (kurulu değil ya da erişim `ic` / `sunucu`) |
| `unknown` | Okunamadı ya da değerlendirilmeyen bir yapılandırma var; tahmin edilmez. Örnekler: servis durmuş, ufw kapalıyken `firewalld`/`nftables` çalışıyor, `DOCKER-USER` zincirinde ek kural, Docker'da `iptables: false` |

`proxy_durum` da `proxy_duvar` bildirir (80/443 yayını için: `atlanir`; kurulu değilken `gerekmez`; `proxy_duvar_engel` yoktur).

`<uyg>_duvar_engel` kartın uyarısı içindir: `engelliyor` → `evet`, `unknown` → `unknown`, diğerleri `hayir`.

**`engelliyor` görünce** (porta ağdan erişmek istiyorsanız; istemiyorsanız erişimi `sunucu` yapın):
- linux-hardening kullanıyorsanız `servers/<ad>/linux-hardening.vars` içindeki `hardening_ufw_extra_allow_host` listesine `from <yönetim ağı> to any port <port> proto tcp` ekleyip linux-hardening'i uygulayın. `hardening_ufw_extra_allow` grup ayarıdır; sunucuya yazarsanız grubun listesini ezer.
- Kullanmıyorsanız sunucuda: `sudo ufw allow from <yönetim ağı> to any port <port> proto tcp`
- Kaynak olarak `any` vermeyin. Sonra uygulama kartında **Kontrol et** ile yeniden okuyun.

**Sınırlar:** yalnız ufw'nin kullanıcı kuralları (`/etc/ufw/user.rules`, IPv4) ve gelen trafik varsayılanı değerlendirilir. `before.rules`'a elle eklenen kurallar, IPv6 kuralları, elle yazılmış iptables/nftables kuralları ile sunucu dışındaki güvenlik duvarları (bulut sağlayıcısı, yönlendirici) okunmaz. `acik` ve `atlanir`, porta ağdan erişimin **denendiği anlamına gelmez**.

### Durum okumaları neden sudo ister (KeyLab uyarıları)

`nginx_durum`, `mariadb_durum`, `redis_durum`, `proxy_durum`, `redisui_durum` ve `pihole_durum` salt okunurdur ama **sudo ister** (`docker_durum` ve `durum` istemez). Nedenleri:

- **Ana klasör ve işaret dosyası** root'a aittir (`0750` / `0640`); bilerek böyle kurulur.
- **Güvenlik duvarı durumu** (`ufw`) root olmadan okunamaz.
- **Konteyner durumu** (`docker inspect`) docker soketine erişim ister.

KeyLab'ın güncel doğrulayıcısı (`keylab components validate`) bu yüzden **28 uyarı** verir (6 kart özeti + 22 ayar okuması; hepsi bu altı eylemden gelir). Sonuç `✅ uyumlu`dur, uyarılar **bilinçli bırakılmıştır**: arayüz bu okumaları arka planda çalıştıramaz, kartın durumu terminalde açılır ve sudo parolası orada girilir (parola arayüze uğramaz). Etkisi: bu kartlar kendiliğinden yenilenmez, **Kontrol et** ile okunur.

Sudo'suz okuma bilerek yapılmadı: işaret dosyasının iznini açmak güvenliği zayıflatır ve duvar ile konteyner okumalarını yine çözmez; okumayı ikiye bölmek altı uygulama için yeni playbook ve VM denemesi demektir. KeyLab'ın Go doğrulayıcısı CI'da koşmaz (CI'daki vendored Python doğrulayıcı bu sudo denetimlerini içermez), bu yüzden bu uyarılar CI'ı etkilemez.

## Nginx Proxy Manager
Model: **dışarıya yalnız proxy açıktır.** Uygulamalar ortak Docker ağında (`kurulum_docker_ag`, varsayılan `kurulum`) port yayınlamadan durur; proxy onlara **konteyner adıyla** ulaşır. Yönlendirmeleri **NPM'nin kendi ekranında** siz tanımlarsınız: bu paket NPM'ye giriş yapmaz, parola istemez ve API'sini kullanmaz.

- **Yalnız Docker** (kimlik `proxy`). Önce Docker taban kurulu olmalı (`docker_kur`); değilse koşu açık mesajla durur. `kurulum_mod` ve `kurulum_dis_erisim` proxy'yi etkilemez.
- **Portlar:** 80 ve 443 **ağa açık**. Yönetim ekranı 81: `kurulum_proxy_yonetim` = `otomatik` (varsayılan), `agdan` ya da `sunucu` ([otomatik kararı](#yönetim-ekranının-yayını-otomatik)). Üç port da boş olmalıdır; biri doluysa (ör. native nginx 80'de) **hiçbir şey değiştirilmeden** durulur.
- Veri: `<ana>/proxy/data` (veritabanı, anahtarlar) ve `<ana>/proxy/letsencrypt` (sertifikalar).

### Kurulumdan HEMEN sonra: ilk giriş
Seçilebilen sürümlerde (2.17.0, 2.17.1) **hazır bir hesap yoktur**: yönetim ekranını **ilk açan kişi yönetici hesabını oluşturur**. Bu yüzden:
1. Kurulum biter bitmez `http://<sunucu>:81` adresini açın ve yönetici hesabını **güçlü bir parolayla** oluşturun.
2. **81'i internete yönlendirmeyin.** `agdan` "yalnız yerel ağ" demek **değildir**: sunucunun bütün arayüzlerinde açar ve Docker'ın yayınladığı port **ufw'ye takılmaz**. Yönetim ekranı yalnız sunucudaysa (`sunucu`) SSH tüneli kullanın: `ssh -L 8181:127.0.0.1:81 <kullanıcı>@<sunucu>`, sonra `http://127.0.0.1:8181`.
3. `sunucu` seçiliyken de ortak Docker ağındaki konteynerler `kurulum-proxy:81`'e ulaşır.

LAB'da 2.17.0 ilk açılışta "hesap yok" bildirdi ve 2.17.1'e yükseltmeden sonra da öyle kaldı. Kaynak: 2.17.1 ve 2.16.0 etiketlerindeki `backend/setup.js` (kullanıcı yalnız `INITIAL_ADMIN_EMAIL`/`INITIAL_ADMIN_PASSWORD` verilirse oluşturulur) ve `backend/routes/users.js` (hesap yokken oturumsuz ilk yönetici oluşturulabilir). Resmi kurulum belgesi hâlâ "varsayılan yönetici oluşturulur" diyor; kaynak kodla çelişiyor. Bu paket `INITIAL_ADMIN_*` **vermez** (NPM o parolayı günlüğüne yazar).

### Yönetim ekranının yayını: otomatik
`proxy_onizle`, `proxy_kur` ve `proxy_yukselt` her koşuda sunucunun **IPv4 arayüz adreslerini** okur (`ip -4 -o addr show`; salt okunur) ve seçimi nedeniyle birlikte ekrana yazar:

| Durum | `otomatik` sonucu |
|---|---|
| Herhangi bir arayüzde genel (internette yönlendirilebilir) IPv4 var | `sunucu` |
| Yalnız özel (`10/8`, `172.16/12`, `192.168/16`), geri döngü, link-local (`169.254/16`), CGNAT (`100.64/10`) ve ayrılmış adresler | `agdan` |
| Adresler okunamadı | `sunucu` (güvenli yön) |

- Elle `agdan` ya da `sunucu` seçimi her zaman üstündür. `agdan` seçiliyken genel adres varsa (ya da adresler okunamazsa) açık uyarı çıkar.
- **IPv6'ya bakılmaz:** 81 yalnız IPv4'te yayınlanır (`0.0.0.0:81`), genel IPv6 adresi onu açmaz. Böylece sağlayıcısı genel IPv6 dağıtan ev ağları `sunucu`'ya düşmez.
- **Sınır: NAT arkasındaki sunucu algılanmaz.** Birçok bulut sağlayıcısı sunucuya yalnız özel adres verir ve genel adresi dışarıdan yönlendirir; yönlendiricide port yönlendirilen ev sunucusu da böyledir. İki durumda da sonuç `agdan` olur ve 81 internetten erişilebilir olabilir. Emin değilseniz `sunucu` seçin ya da sağlayıcının güvenlik duvarında 81'i kapalı tutun.
- Kurulu proxy'de sonuç değişecekse (ör. sunucuya genel adres eklendi) önizlemede `DEĞİŞECEK proxy yönetim erişimi …` satırı çıkar; uygulama yalnız `proxy_kur` / `proxy_yukselt` ile olur.
- `proxy_durum` her zaman **gerçek yayını** bildirir (`proxy_yonetim=agdan|sunucu`), seçimi değil.

### Bir uygulamayı proxy'ye hedef göstermek
Örnek: Docker modundaki nginx'i yalnız proxy üzerinden yayınlamak.
1. `kurulum_nginx_erisim=ic` ile `nginx_kur` (nginx port yayınlamaz, `kurulum` ağında kalır). Kurulu nginx native ise önce kaldırıp Docker modunda kurun.
2. NPM ekranında **Proxy Hosts → Add** (ekran adları bu pakette denenmedi): Domain Names = alan adınız, Scheme = `http`, **Forward Hostname = `kurulum-nginx`**, **Forward Port = `80`** (konteynerin **iç** portu; sunucuya yayınlanan port değil).
3. HTTPS için SSL sekmesinden sertifika isteyin (alan adı sunucuya yönlenmiş ve 80/443 internetten erişilebilir olmalı).

Kural: ad `kurulum-<uygulama>`, port konteyner portu (nginx 80). **Native** kurulan uygulamalar konteyner adıyla erişilemez; `127.0.0.1`'e bağlı olanlara proxy konteynerinden ulaşılamaz. MariaDB ve Redis HTTP değildir; onları Proxy Host olarak tanımlamayın.

### Sürüm, yükseltme, kaldırma
- Sabit etiket `jc21/nginx-proxy-manager:2.17.1` (varsayılan; 2026-11-19 yayını, güvenlik düzeltmeleri içeren 2.17.0'ın üstüne bir hata düzeltmesi). `2.17.0` yükseltme yolu için listededir. 2.16.0 ve öncesi listede **yoktur** (2.17.0'daki güvenlik düzeltmelerini içermez).
- `proxy_yukselt` konteyneri durdurup `data/` ve `letsencrypt/` kopyasını `<ana>/proxy/yedek/<tarih>/` altına alır (0700), yeni imajı çeker ve başlatır. Geri düşürme yoktur. Yükseltme sırasında yönlendirilen siteler kesilir.
- Kaldırma: `proxy_kaldir` (ya da `kurulum_yazilim=proxy` ile `kaldir`). Konteyner gider; hesap, yönlendirmeler ve sertifikalar kalır, yeniden kurunca geri gelir.
- NPM açılışta internetten IP aralığı listeleri ve gerektiğinde certbot eklentileri indirir; sunucunun giden bağlantısı kapalıysa davranış **denenmedi**.

## Redis Insight
Redis'in resmi web arayüzü (kimlik `redisui`). **Lisansı SSPL v1'dir** (OSI onaylı açık kaynak değildir); paket yalnız resmi imajı çeker, dağıtmaz (hukuki yorum değildir). Lisans ve kullanım koşullarını **ilk açılışta arayüzde siz onaylarsınız**: paket sizin adınıza onaylamaz.

> **Arayüzün KENDİ GİRİŞİ YOKTUR.** Ekrana ulaşan herkes Redis verisini okuyup değiştirebilir. Bu yüzden ağa açma seçeneği yoktur. **Ortak Docker ağındaki her konteyner** (proxy dahil, diğer uygulamalarınız da) `kurulum-redisui:5540` adresine girişsiz ulaşır.

- **Gerek:** bu paketin **Docker modunda** kurduğu Redis (`redis_kur`, `kurulum_redis_mod=docker`). Redis yoksa ya da native ise hiçbir şey değiştirilmeden durulur. Arayüz kuruluyken Redis **kaldırılamaz** (`redis_kaldir` ve `kaldir` durur; önce `redisui_kaldir`).
- **Erişim:** `kurulum_redisui_erisim` = `ic` (varsayılan; sunucuda port yayınlanmaz) ya da `sunucu` (`127.0.0.1:5540`; `ssh -L 5540:127.0.0.1:5540 <kullanıcı>@<sunucu>`, sonra `http://127.0.0.1:5540`).
- **Bağlantı:** `RI_REDIS_HOST=kurulum-redis`, port 6379; parola sunucuda `<ana>/redis/.env`'den `<ana>/redisui/.env`'e (0600) kopyalanır. Redis parolasını değiştirirseniz `redisui_kur` yeniden kopyalar ve konteyneri yeniden yaratır. Tanımlı bağlantı **koşulları onayladıktan sonra** listede görünür (kaynak kodu 3.10.2; LAB'da onay verilmediği için **doğrulanmadı**).
- **Şifreleme anahtarı:** `RI_ENCRYPTION_KEY` sunucuda üretilir, `<ana>/redisui/.env`'de 0600 durur; yükseltmede ve yeniden kurulumda korunur. Anahtar kaybolursa arayüzün sakladığı veriler okunamaz. Onay ekranındaki şifreleme seçeneğinin davranışı **doğrulanmadı**.

### Nginx Proxy Manager ile açmak
1. Redis Insight `ic` modunda kurulu olsun (varsayılan).
2. NPM'de **Access Lists** altında kullanıcı adı ve güçlü parolayla bir erişim listesi oluşturun. **Bunu yapmadan yönlendirme eklemeyin.**
3. **Proxy Hosts → Add**: Domain Names = ayrı bir alt alan adı, Scheme = `http`, Forward Hostname = `kurulum-redisui`, Forward Port = `5540`, **Websockets Support** açık, **Access List** = 2. adımdaki liste. SSL sekmesinden sertifika isteyip HTTPS'i zorunlu yapın (aksi halde parola düz gider).
4. Alt yol (`/redisinsight` gibi) yerine ayrı alan adı kullanın.

**Doğrulanmadı:** NPM ekran adları, websocket ayarının gerekliliği, erişim listesiyle birlikte arayüzün çalışması ve uzun isteklerde zaman aşımı (Redis belgesi vekil sunucuda 30 saniyeden uzun istek süresi ister).

### Sürüm, yükseltme, kaldırma
- Sabit etiket `redis/redisinsight:3.10.2` (varsayılan; 2026-11-24 hata düzeltme yayını). `3.10.1` yükseltme yolu için listededir; ikisi de 3.10.0'daki güvenlik güncellemesini içerir. amd64 ve arm64 imajı vardır.
- `redisui_yukselt` konteyneri durdurup `data/` ve `.env` kopyasını `<ana>/redisui/yedek/<tarih>/` altına alır (0700). Geri düşürme yoktur.
- Kaldırma: `redisui_kaldir` (ya da `kurulum_yazilim=redisui` ile `kaldir`). Konteyner gider; veri ve anahtar kalır. Redis'e dokunulmaz.

## Pi-hole
Lab ağının DNS sunucusu (kimlik `pihole`, yalnız Docker, resmi imaj `pihole/pihole:2026.11.0`). Amaç: Nginx Proxy Manager'daki adların ağda çözülmesi.

> **Pi-hole kapanırsa ağda ad çözümü durur** (sunucu kapanınca, yeniden başlarken, yükseltmede, ayar değişince, kaldırınca). Yönlendiricide DNS adresini değiştirmeden Pi-hole'u kaldırmayın.

- **Ağ:** DNS (53 TCP ve UDP) **yalnız sunucunun yerel IPv4 adresine** yayınlanır (varsayılan rotanın arayüzündeki `10/8`, `172.16/12` ya da `192.168/16` adresi). `0.0.0.0` değil: `systemd-resolved`'ın `127.0.0.53` dinleyicisiyle çakışmaz. **Sunucunun kendi çözümleyici ayarına dokunulmaz.**
- **Durduğu durumlar** (hiçbir şey değişmeden): sunucuda herhangi bir arayüzde **genel IPv4** varsa (açık DNS çözümleyici olmasın), adresler okunamazsa, yerel adres yoksa, o adreste 53 doluysa. NAT arkasında dışarıdan 53'ü yönlendiren bir kurulum bu yolla **algılanmaz**: yönlendiricide 53'ü internetten sunucuya **yönlendirmeyin**.
- **DHCP ve NTP sunucusu kapalıdır** (DHCP yönlendiricide, saat chrony'de); ek konteyner yetkisi verilmez. `dnsmasq` dinleme modu `ALL`: Docker köprü ağında belge bunu ister; dışa açıklığı tek adresli yayın sınırlar. Docker yayını **ufw'ye takılmaz**. Ortak Docker ağındaki konteynerler de sorgulayabilir.
- **Sunucunun IP'si:** paket ağ yapılandırmasını **değiştirmez**. Adres DHCP'den geliyorsa önizleme, kurulum ve `pihole_durum` bunu **bilgi** olarak söyler (`pihole_ip=dhcp`). Yönlendiricideki **rezervasyonlu** kira da sunucuda DHCP göründüğü için bu bir uyarı değildir. Adres değişirse Pi-hole eski adrese bağlı kalır: `pihole_onizle` `DEĞİŞECEK` yazar, `pihole_kur` yeni adrese taşır.
- **Arayüz:** `kurulum_pihole_arayuz` = `agdan` (varsayılan; `http://<yerel-ip>:8081`, düz HTTP) · `ic` (port yok; Nginx Proxy Manager'dan `kurulum-pihole:80`) · `sunucu` (`127.0.0.1`). 80/443 kullanılmaz (proxy'nindir).
- **Yönetici parolası** sunucuda üretilir, `<ana>/pihole/yonetici-parolasi` dosyasında (0600) durur ve korunur; konteynere docker secret olarak verilir. Okumak için KeyLab'da Pi-hole kartındaki **Parolayı kopyala** ya da sunucuda: `sudo cat /srv/homelab/pihole/yonetici-parolasi` ([parolayı nasıl alırım](#parolayı-nasıl-alırım)). Parola değiştirmek için dosyayı silip `pihole_kur` çalıştırmak **yeterli olmayabilir** (denenmedi). Parola ortam değişkeniyle verildiği için arayüzden değiştirilemez.
- **Yerel adlar:** `kurulum_pihole_alan` (varsayılan `lab.home.arpa`; `yok` = kapalı) altındaki **her ad** `kurulum_pihole_alan_hedef` adresine (`otomatik` = bu sunucu) çözülür (`address=/<alan>/<ip>` ve `local=/<alan>/`: bu alanın sorguları dışarı iletilmez).
- **Üst DNS:** `kurulum_pihole_ust_dns` (varsayılan `1.1.1.1` ve `9.9.9.9`: sorgularınız bu sağlayıcılara gider).
- Ayarlar ortam değişkeniyle verildiği için arayüzde **salt okunur** görünür; değiştirmek için paket değişkenlerini kullanın. İlk açılışta engel listesi internetten indirilir.

### Yönlendiricide yapılacaklar (MikroTik RouterOS; komutlar **doğrulanmadı**)
Adresler örnektir; kendi ağınıza göre değiştirin.
1. Sunucuya sabit kira: `/ip dhcp-server lease make-static [find where address=192.168.88.10]`
2. DHCP ile istemcilere DNS olarak Pi-hole'u verin: `/ip dhcp-server network set [find where address=192.168.88.0/24] dns-server=192.168.88.10`
3. İstemcilerde kirayı yenileyin (ağ bağlantısını kapatıp açın); `nslookup test.lab.home.arpa` sunucunun adresini dönmeli.
4. Farklı bir alt ağdaysanız güvenlik duvarında o ağdan sunucunun 53 numaralı portuna (TCP ve UDP) izin verin.
5. İkinci bir DNS adresi (ör. yönlendirici) verirseniz istemciler onu da kullanır: yerel adlar ve engelleme tutarsızlaşır.

### Nginx Proxy Manager ile yerel adlar
Pi-hole `*.lab.home.arpa` → sunucu adresi döner; NPM aynı sunucuda 80/443'ü dinler. NPM'de **Proxy Hosts → Add**: Domain Names = `redis.lab.home.arpa`, Forward Hostname = `kurulum-redisui`, Forward Port = `5540` (Redis Insight için **erişim listesi** de tanımlayın); Pi-hole arayüzü için `pihole.lab.home.arpa` → `kurulum-pihole`:`80` (`kurulum_pihole_arayuz=ic`). `home.arpa` adlarına Let's Encrypt sertifika **vermez**; HTTPS için kendi sertifikanız gerekir. NPM ekran adları **doğrulanmadı**.

### Sürüm, yükseltme, kaldırma
- Listede yalnız `2026.11.0` vardır: önceki sürümler (2026.10.1 dahil) onda kapatılan güvenlik açıklarını içerir. Yeni sürüm paket güncellemesiyle eklenir; `pihole_yukselt` daha yeni bir listeli sürüme yükseltir.
- `pihole_yukselt` Pi-hole'u durdurup `data/` ve parola dosyasının kopyasını `<ana>/pihole/yedek/<tarih>/` altına alır, yeniden başlatır, sonra yeni imajı çeker. Geri düşürme yoktur.
- `pihole_kaldir` konteyneri kaldırır; `data/` ve parola kalır, yeniden kurunca aynı ayar ve parola kullanılır.

## Yükseltme, kaldırma ve geri alma kapsamı (dürüstçe)
- **Yükseltme (`yukselt`)** yalnızca docker modunda ve daha yeni sürüme: önce döküm/yedek (`<ana>/<yazılım>/yedek/<tarih>/`, dizin 0700, dosya 0600; MariaDB `mariadb-dump --all-databases`, Redis `SAVE` + veri kopyası, nginx web kökü ve compose.yml), sonra yeni imaj çekilir, sonra compose güncellenir. **Geri düşürme yoktur**; eski sürüme dönmek için yedeği kendiniz geri yüklersiniz (bu paket geri yüklemeyi yapmaz). **Native sürüm yükseltme v0.1'de yok** (apt'i kendiniz yönetin).
- **Kaldır (`<uyg>_kaldir` ya da `kaldir`)** veriye dokunmaz: docker modunda `compose down` (`-v` yok); veri klasörü, `.env` (parola) ve `compose.yml` kalır. Native'de servis durur/devre dışı kalır, paket `apt remove` ile çıkar (**purge yok**), yapılandırma ve veri kalır. Kaldırılan yazılım işarette `kaldirilan` altında kalır; yeniden `kur` aynı veriyi ve aynı parolayı kullanır. Veriyi silmek sizin elinizdedir. Docker taban kaldırma v0.1'de yok.
- **Uygulama başına kaldırma** (`nginx`, `mariadb`, `redis`, `proxy`, `redisui`, `pihole`): önce `<uyg>_kaldir_onizle` neyin gideceğini ve kalacağını yazar, sonra `<uyg>_kaldir` (e/h onaylı). `kurulum_yazilim` ve mod seçimi etkisizdir, kurulu mod esas alınır; uygulama kurulu değilse hiçbir şey değiştirilmez. **Redis Insight kuruluyken Redis kaldırılamaz** (`redis_kaldir`, önizlemesi ve genel `kaldir` durur; önce `redisui_kaldir`). Proxy'ye teknik bağımlılık yoktur, engel konmaz: önizleme yönlendirilen sitelerin erişilemez olacağını yazar.
- **Geri almaz:** kurulan Docker/apt paketlerini, çekilmiş imajları, oluşturulan `kurulum` Docker ağını. Zamanlayıcılı geri alma güvenlik ağı yoktur (ssh/ufw/PAM'a dokunulmaz, erişimi kesmez).

## Neyin denendiği
Ayrıntı sonuçlar CHANGELOG'dadır. Özet:
| Ne | Sonuç |
|---|---|
| `component_validate.py . --strict --unsigned` (`git archive` arşivi) | temiz |
| LAB (Colima + systemd'li `ubuntu:26.04` arm64 konteyneri, iç içe Docker): `lab-docker.bats` / `lab-native.bats` / `lab-preview.bats` / `lab-apt.bats` | 21/21, 11/11, 8/8 ve 7/7: idempotans, yükseltmede veri duruyor, kaldır veriyi bırakır, parola sızmıyor (ayrıntı CHANGELOG) |
| `test/run-all.sh` (statik desen denetimi, release betikleri, tutarlılık) | yeşil |
| LAB: `lab-duvar.bats` (güvenlik duvarı okuması, **gerçek ufw**; ikinci konteynerden erişim denemesiyle) | 13/13. Yalnız LAB konteyneri; gerçek VM, Debian 13 ve linux-hardening kurallarıyla **denenmedi** |
| **Gerçek VM** ubuntutest (Ubuntu 26.04 **amd64**, hardening'siz, doğrudan playbook) | ✅ Docker taban (kur, ikinci kur changed=0); docker modu nginx/MariaDB/Redis kur + ikinci kur changed=0, parola sızıntısı 0 eşleşme, **yükseltme** (MariaDB 10.11.19→11.4.13 veri duruyor, Redis 7.2.17→7.4.12 anahtar duruyor, nginx 1.30.6→1.31.8), **kaldır** (veri/.env/compose kalır; Redis yeniden kur veri ve parolayı korudu); **native** nginx/MariaDB/Redis kur + ikinci kur changed=0. Ayrıntı CHANGELOG |
| Gerçek VM: V04 (indeks toparlama) ve V05 (saat sapması uyarısı) düzeltmeleri — LAB'da sınandı (faketime), VM'de **denenmedi** | **denenmedi** |
| Gerçek VM: hardening'li iki sıralı tur, native Redis'te yeni parola üretimi, düzeltilmiş native Redis `preview`, sshpocket menüsü | **denenmedi** |
| LAB: `lab-redisui.bats` (Redis Insight: docker Redis ön koşulu, erişim, parola/anahtar gizliliği, yükseltme) | 15/15. Koşullar **kabul edilmedi**: onaydan sonraki arayüz, tanımlı bağlantının görünmesi ve NPM üzerinden erişim **denenmedi**; gerçek VM **denenmedi** |
| LAB: `lab-kaldir.bats` (uygulama başına kaldırma: yalnız kendi uygulaması, veri ve gizli değerler kalır, Redis bağımlılık engeli) | 11/11. Yalnız LAB konteyneri; gerçek VM ve KeyLab düğmesi **denenmedi** |
| LAB: `lab-pihole.bats` (yalnız yerel adreste DNS, yerel alan ve dış ad çözümü, genel IP ve port çakışmasında durma, parola gizliliği, yükseltme, kaldırma) | 17/17. Engel listesi indirme LAB'da TLS filtresi yüzünden başarısız oldu (**engelleme denenmedi**); gerçek VM, MikroTik, yeniden başlatma sonrası davranış **denenmedi** |
| Debian 13 (konteyner dahil); `kurulum_docker_kaynak=dagitim` | **denenmedi** (yalnızca Debian deposunun varlığı `apt -s` ile görüldü). Profil `planned` kalır; v0.1.0 yalnızca Ubuntu 26.04 içindir |
| amd64 (LAB arm64) | **denenmedi** |

## Geliştirme
```bash
python3.13 -m venv .venv && .venv/bin/pip install --require-hashes --only-binary :all: -r requirements.txt
python3 -I tools/validate/component_validate.py . --strict --unsigned
# güncel (Go) doğrulayıcı: CI'daki keylab-dogrulayici işi KeyLab'ı sabit commit'ten derler; yerelde (KeyLab ikilisiyle):
#   keylab components validate <git archive arşivi: utility-<sürüm>.tar.gz> --unsigned
test/run-all.sh
LAB_CA_FILE=<gerekirse kök sertifika.pem> bats test/e2e/lab-docker.bats test/e2e/lab-native.bats test/e2e/lab-preview.bats test/e2e/lab-apt.bats test/e2e/lab-duvar.bats test/e2e/lab-proxy.bats test/e2e/lab-redisui.bats test/e2e/lab-kaldir.bats test/e2e/lab-pihole.bats test/e2e/lab-parola.bats   # Colima/Docker gerekir
```
LAB notu: iç içe Docker için `/var/lib/docker` ve `/var/lib/containerd` ayrı volume'dür (yalnızca LAB; gerçek VM'de gerekmez). Ağda TLS'i araya giren bir güvenlik yazılımı varsa kök sertifikası yalnızca LAB konteynerine eklenir (`LAB_CA_FILE`); doğrulama kapatılmaz, paket buna bağımlı değildir.
Yayın: `scripts/release.sh` / `release-publish.sh` (imza anahtarı ve yayın **kullanıcıdadır**). `release-publish.sh` Release doğrulandıktan sonra imzalı paket indeksini (`syhgorath/sshpocket-index`, `SSHPOCKET_INDEX_DIR`) günceller; normal sürümde `components.lock` PR'ı **gerekmez**. İndeks hatası Release'i geçersiz kılmaz: `index-publish.sh` tek başına yeniden çalıştırılabilir. İndeks deposunda yalnızca yerel commit oluşur, push kullanıcıdadır.

### GitArc düğmeleriyle
Depodaki `.gitarc.json`, GitArc'ın iki bölümünü bu depoya bağlar:

- **Test:** `scripts/local-test.sh` (`quick` ya da `full`). Elle de koşar. CI'ın yerini tutmaz.
- **Release > özel betik:** `scripts/release-gitarc.sh`. Önce "Deneme" açık koşun (varsayılan), sonra kapatıp yayımlayın. Passphrase macOS penceresinde bir kez sorulur. Sürüm, `VERSION` ile aynı yazılmalıdır; `VERSION` ve `CHANGELOG.md` önce sürüm PR'ıyla yükselir.

GitArc'ın **"Tag & GitHub Release"** eylemini bu depoda kullanmayın: imzalı dosyaları yüklemeden Release açar, paket indeksi de güncellenmez. GitArc koşuyu 120 saniyede keser; vakit azaldıysa betik etiket atmadan durur, o zaman terminaldeki komutu kullanın.
