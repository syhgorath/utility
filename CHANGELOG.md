# Changelog

Biçim [Keep a Changelog](https://keepachangelog.com/) esas alınmıştır.

## [Unreleased]

## [0.3.0] - 2026-12-31

KeyLab 4.0.17 ya da üstü gerekir. Yayımlanmamış 0.2.1'in değişiklikleri de bu sürümle gelir (aşağıdaki bölüm).

### Eklendi
- **Uygulama başına okuma:** `docker_durum` (sudo istemez), `nginx_durum`, `mariadb_durum`, `redis_durum`. Salt okunur; her biri yalnız kendi uygulamasını okur ve bildirir. Uygulama ayar kartlarının özeti ve `state.action` bu eylemlere taşındı (Saat ve Sistem kartları değişmedi).
- **Parolayı kopyala:** `mariadb`, `redis` ve `pihole` ayar kartları parola dosyasının yerini bildirir (`setting_cards[].secret`); KeyLab kartta kopyalama düğmesi gösterir. Parola paket çıktısına girmez. MariaDB'de yalnız Docker kurulumu için geçerlidir. **Yeni KeyLab gerektirir:** alanı tanımayan ama ayar kartlarını denetleyen KeyLab paketi reddeder.
- **Pi-hole** (kimlik `pihole`, yalnız Docker, `2026.11.0`): `pihole_durum`, `pihole_onizle`, `pihole_kur`, `pihole_yukselt`, `pihole_kaldir_onizle`, `pihole_kaldir`, `pihole` ayar kartı. DNS yalnız sunucunun yerel IPv4 adresine yayınlanır; genel IPv4 varsa ya da 53 doluysa değişiklik yapılmadan durur; sunucunun çözümleyici ayarı değişmez; DHCP/NTP kapalı. Yeni değişkenler `kurulum_pihole_arayuz`, `_arayuz_port`, `_alan` (`lab.home.arpa`), `_alan_hedef`, `_ust_dns`, `_surum`; `kurulum_yazilim`'e `pihole`. Yönetici parolası sunucuda üretilip secret dosyasında korunur. `kurulum_durum` `pihole_kurulu` bildirir; `pihole` `kurulu`/`portlar` listelerine girmez. LAB'da sınandı; gerçek VM'de ve MikroTik'te **denenmedi**.
- **Uygulama başına kaldırma:** `nginx_`, `mariadb_`, `redis_`, `proxy_`, `redisui_` için `<uyg>_kaldir_onizle` (salt okunur; neyin gideceğini ve kalacağını yazar) ve `<uyg>_kaldir` (e/h onaylı, yıkıcı değil, veri kalır). Redis Insight kuruluyken `redis_kaldir` **ve genel `kaldir`** hiçbir şey değiştirmeden durur. Docker tabanı için kaldırma yok. LAB'da sınandı; gerçek VM'de **denenmedi**.
- **Redis Insight** (kimlik `redisui`, yalnız Docker, SSPL): `redisui_durum`, `redisui_onizle`, `redisui_kur`, `redisui_yukselt`, `redisui` ayar kartı (erişim, sürüm). Yeni değişkenler `kurulum_redisui_erisim` (`ic` varsayılan | `sunucu`; ağa açma yok) ve `kurulum_redisui_surum` (`3.10.2` varsayılan | `3.10.1`); `kurulum_yazilim`'e `redisui`. Bu paketin Docker Redis'ini ister. Redis parolası sunucuda kopyalanır, şifreleme anahtarı sunucuda üretilip korunur; kullanım koşulları önceden onaylanmaz. Kendi girişi yoktur. `kurulum_durum` `redisui_kurulu` bildirir; `redisui` `kurulu`/`portlar` listelerine girmez. LAB'da sınandı; gerçek VM'de **denenmedi**.
- **Nginx Proxy Manager** (kimlik `proxy`, yalnız Docker): `proxy_durum`, `proxy_onizle`, `proxy_kur`, `proxy_yukselt`, `proxy` ayar kartı (yönetim erişimi, sürüm). Yeni değişkenler `kurulum_proxy_yonetim` (`otomatik` varsayılan: genel IPv4 varsa ya da adres okunamazsa `sunucu`, yoksa `agdan`; NAT arkası algılanmaz | `agdan` | `sunucu`) ve `kurulum_proxy_surum` (`2.17.1` varsayılan | `2.17.0`); `kurulum_yazilim`'e `proxy`. 80/443 ağa açık; 80, 443, 81'den biri doluysa değişiklik yapılmadan durur. Paket NPM'ye giriş yapmaz, parola üretmez/istemez. `kurulum_durum` `proxy_kurulu` bildirir; `proxy` `kurulu`/`portlar` listelerine girmez. LAB'da sınandı; gerçek VM'de **denenmedi**.
- **Güvenlik duvarı bilgisi:** `nginx_durum`, `mariadb_durum`, `redis_durum` salt okunur olarak `<uyg>_duvar` (`acik|kisitli|engelliyor|atlanir|gerekmez|unknown`) ve `<uyg>_duvar_engel` (`evet|hayir|unknown`) bildirir; uygulama kartının özetine **Güvenlik duvarı** ve **Duvar engeli** eklendi, uyarı yalnız `engelliyor`'da. ufw'ye yazılmaz, port açılmaz. `agdan` seçeneğinin açıklaması "ağdaki herkes" yerine native'de ufw izni gerekebileceğini söyler. Sınırlar README'de.
- **Seçenek açıklamaları:** erişim, mod ve Docker kaynağı ayarlarında `settings[].value_labels` (listede "değer — açıklama"; kaydedilen değer aynı); KeyLab'ın yeni sürümünü gerektirir.
- Erişim ve mod açıklamaları netleştirildi (davranış değişmedi): `otomatik` kurulu uygulamanın erişimini her durumda **korumaz**; genel dış erişim kapalıyken dışarı açık uygulama kapanır, docker'da iç ağdaki uygulama iç ağda kalır.
- **Sabit hedefli eylemler:** `docker_onizle/kur/yukselt`, `mariadb_onizle/kur/yukselt`, `redis_onizle/kur/yukselt` (`nginx_*` deseni). `docker_yukselt` **her zaman reddeder** (Docker taban yükseltmesi desteklenmez).
- **Uygulama başına mod:** `kurulum_nginx_mod`, `kurulum_mariadb_mod`, `kurulum_redis_mod` (`otomatik` varsayılan = `kurulum_mod`; verilmezse davranış değişmez). Kurulu uygulamada mod değiştirilemez.
- **`kurulum_durum` genel özet oldu** (12 anahtar): eski dört anahtar (`ana_durum`, `docker`, `kurulu`, `portlar`), `nginx_kurulu`, `mariadb_kurulu`, `redis_kurulu`, `proxy_kurulu`, `redisui_kurulu`, `pihole_kurulu`, `docker_kurulu`, `docker_servis`. Mod, port, sürüm ve erişim uygulamanın kendi okumasındadır. `kurulu`/`portlar` 64 karakterde kesilir (README); tutarlılık denetimi taşmayı yakalar.
- **Ayar kartları:** `docker`, `mariadb`, `redis` (katalog kimlikleriyle aynı) ve nginx'e mod ayarı; `state.not_applicable` KeyLab'ın yeni sürümünü gerektirir.

### Düzeltilen
- **Native MariaDB ilk kurulumda port/erişim uygulanmıyordu (v0.1.0 ve v0.2.0 etkilenir):** paket servisi varsayılan ayarla (127.0.0.1:3306) başlatıyor, koşu başarılı bitiyor ve kayda istenen adresi yazıyordu. Artık native MariaDB ve Redis'te dinlenen adres sunucudan okunur, farklıysa servis yeniden başlatılır, uygulanamazsa koşu hata verir (dosya doğru ama servis eski adreste kalmış durum da düzelir).

### Değişti
- **`scripts/release-publish.sh` indekse asgari KeyLab sürümünü yazar** (`requires_sshpocket`, 4.0.17): eski KeyLab bu sürümü önermez.
- **Python 3.12 desteği kalktı:** paket eylemlerini çalıştıran bilgisayarda Python 3.13 ya da 3.14 gerekir (`brew install python@3.13`). Yönetilen sunucudaki Python etkilenmez.
- `ansible-core` 2.21.5 → 2.22.1.
- **GitArc ile yerel test ve yayın** (geliştirici aracı): `.gitarc.json` GitArc'ın Test ve Release düğmelerini `scripts/local-test.sh` ile `scripts/release-gitarc.sh` betiklerine bağlar. Yayın varsayılan olarak denemedir; imza passphrase'i ayrı pencerede bir kez sorulur, süre yetmeyecekse etiket atılmaz. Bu dosyalar pakete girmez.
- Kontrol makinesinde Python **3.15 kabul edilmiyor** (`>=3.13,<3.15`): paket 3.15 ile henüz denenmiyor. KeyLab uygun bir Python varsa onu seçer, yoksa hangi sürümün gerektiğini yazar.
- README: durum okumalarının (`nginx_durum` vb.) neden sudo istediği ve KeyLab doğrulayıcısının 28 uyarısının bilinçli bırakıldığı belgelendi (kod değişmedi).
- CI'a `ansible-lint` eklendi (`lint` işi; yalnız geliştirme, pakete girmez, davranış değişmedi).
- **Hızlandırma: SSH pipelining açıldı** (`ansible.cfg`). Modüller sunucuya dosya olarak kopyalanmaz; görev başına daha az gidiş geliş. Yeni sunucuda bir kez zararsız `[WARNING]: Module remote_tmp /root/.ansible/tmp did not exist …` satırı çıkar (klasör oluşturulur, tekrarlamaz). Gerçek VM'de (Ubuntu 26.04) nginx tek tık zinciri tek koşuda 146 sn → 91 sn. **Sınır:** sudoers'ta `Defaults requiretty` olan sunucuda `sudo` isteyen eylemler `must have a tty` hatasıyla durur (Debian/Ubuntu varsayılanında yok; çözüm README'de).
- Durum değer sözleşmesi (yayımlanmamış nginx anahtarları): native `<uyg>_surum=dagitim` (önceden dpkg sürümü), yalnız iç ağda `<uyg>_port=ic` (önceden `yok`).

### Eklendi
- **Sabit hedefli nginx eylemleri:** `nginx_onizle`, `nginx_kur` (ön koşul `nginx_onizle`), `nginx_yukselt` (yıkıcı, sunucu adıyla onay). `kurulum_yazilim` bu eylemlerde etkisizdir; kurulu nginx'in modu korunur (`kurulum_mod` yalnız yeni kurulumda). Eylem sonuç satırı `utility.nginx_*`.
- **nginx durum anahtarları** (sunucudaki gerçek durumdan; `nginx_durum`'da, `nginx_kurulu` ayrıca `kurulum_durum`'da): `nginx_kurulu` (`evet|durmus|hayir|unknown`), `nginx_mod`, `nginx_port`, `nginx_surum`, `nginx_erisim` (`ic|sunucu|agdan`); kurulu değilken `yok`, okunamazsa `unknown`.
- **KeyLab nginx ayar kartı:** `setting_cards` `nginx` ve üç ayar (port, ağ erişimi, sürüm); `state.absent` / `state.ignore` KeyLab'ın yeni sürümünü gerektirir.
- Kurulu uygulamada yayın portu ya da erişimi değişecekse `kur`/önizleme çıktısında `DEĞİŞECEK` uyarısı.
- **Uygulama başına ağ erişimi:** `kurulum_nginx_erisim`, `kurulum_mariadb_erisim`, `kurulum_redis_erisim` = `otomatik` (varsayılan) | `ic` (yalnız iç ağ: port yayınlanmaz, port denetimi yapılmaz, ortak `.env`'de `<YZ>_HOST_PORT` silinir; yalnız docker modu, native'de reddedilir) | `sunucu` (127.0.0.1) | `agdan` (0.0.0.0). `kurulum_dis_erisim` yalnız `otomatik` iken etkilidir.
- **İç ağ adı:** `kurulum_docker_ag` (varsayılan `kurulum`). Docker uygulaması kuruluyken ad değişimi reddedilir; kayıtlı ad sunucudaki işarettedir (`docker_ag`) ve `.env`'deki `KURULUM_DOCKER_AG` güncel tutulur. Aynı adlı mevcut ağ bridge değilse reddedilir; bridge ise katılınır.

### Değişti
- **Davranış değişikliği (yalnız YENİ kurulum):** docker modunda yeni MariaDB ve Redis kurulumu artık **port yayınlamaz** (`127.0.0.1:3306` / `127.0.0.1:6379` açılmaz). Eski davranış için `kurulum_mariadb_erisim=sunucu` / `kurulum_redis_erisim=sunucu`. **Kurulu uygulamalar değişmez** (konteyner yeniden yaratılmaz; ilk `kur` yalnız sunucudaki kayda `erisim` ve `docker_ag` alanlarını ekler). `kaldir` sonrası yeniden kurulum "yeni" sayılır.
- **ufw uyarısı moda göre:** Docker yayınında artık ufw kuralı önerilmez; Docker'ın yayınladığı portun ufw'ye takılmadığı söylenir. Native `agdan`'da kural önerisi sürer.
- LAB'da sınandı (`test/e2e/lab-ag.bats`); gerçek VM'de **denenmedi**.

### Düzeltildi
- nginx, MariaDB ve Redis'in mod ayarı kaldırma için yanlış yeri gösteriyordu; artık uygulamanın kartındaki **Kaldır** düğmesini söylüyor.

## [0.2.1] - 2026-11-21 (ayrı yayımlanmadı; 0.3.0 ile geldi)

### Eklendi
- `component.json`'a üst düzey **`settings`** alanı (KeyLab "Ayar kartları"): `ntp_kaynaklari`, `ntp_saat_adimlama`, `ntp_saat_kontrolcuden`, `saat_dilimi`, `sistem_dili`. Her ayar bir değişkeni uygulayan eyleme (`apply_via`) ve varsa sunucudaki gerçek değeri okuyan duruma (`state`) bağlar. Alan `items` içinde değil üst düzeydedir: yayımlanmış KeyLab üst düzeydeki bilinmeyen alanı yok sayar. Üst düzey **`setting_cards`** iki kart tanımlar (`saat`: Saat (NTP), `sistem`: Sistem) ve her ayar `card` alanıyla birine bağlanır (katalogda kart + ayar penceresi). `saat` kartına sağlık özeti (**`summary`**, `ntp_durum`'dan): Senkron, chrony, Sapma, Seçili kaynak, Kontrol makinesine fark. Uyarıyı yalnız senkron (`yes` değilse), sapma (|değer| > 1000 ms) ve kontrol makinesine fark (> 300 sn) verir; chrony ve seçili kaynak yalnız bilgidir (chrony'siz ama senkron sunucu sorunlu sayılmasın). Eylemler, değişkenler ve playbook davranışı **değişmedi**. KeyLab tarafında ve gerçek VM'de **denenmedi**.
- `ntp_durum` artık `utility.sources`'taki **gerçek sunucu listesini** de bildirir: `ntp_kaynak_1 … ntp_kaynak_8` (yalnız host adı; `server`/`pool` öneki ve `iburst` yok; kullanılmayan anahtar yazılmaz). Sonuç satırı değeri ≤64 karakter olup `/`, boşluk ve virgül taşıyamadığı için her kaynak ayrı anahtardır (en çok 8; `outputs.keys` 10 → 18). Amaç: KeyLab'ın ayar kartında "istenen" ile "sunucudaki gerçek" NTP listesini yan yana göstermek (sapma). Mevcut anahtarlar ve sıraları değişmedi (yeni anahtarlar `yonetilen_kaynak`'tan önce eklendi). `lab-utility.bats`'a doğrulama eklendi.

### Düzeltilen
- **GÜVENLİK (native nginx; v0.1.0 ve v0.2.0 etkilenir):** aynı portta `kurulum_dis_erisim` değiştirmek **uygulanmıyordu**. `systemctl reload` yeni adrese bağlanamıyor ("Address already in use"), eski dinleme kalıyor, `kur` başarılı bitiyor ve ikinci koşu fark görmüyordu: dışarıya açık nginx'i `false` yapmak portu **`0.0.0.0`'da açık bırakıyordu** (tersinde de açılmıyordu). Artık dinlenen adres sunucudan (`ss`) okunur: adres değişiminde nginx **yeniden başlatılır** (kısa kesinti; yalnız port değişiminde reload sürer), koşu sonunda adres doğrulanır ve uygulanamadıysa koşu **hata verir**. Daha önce etkilenmiş sunucu (dosya "kapalı", servis açık) `kurulum_onizle`'de fark olarak görünür ve `kur` ile düzelir. Davranış değişikliği: aynı portu başka bir adresle dinleyen elle eklenmiş bir nginx sitesi varsa `kur` artık hata verir. LAB'da sınandı (`test/e2e/lab-nginx-yonetim.bats`); gerçek VM'de **denenmedi**. **Paketi güncelleyemeden geçici çözüm:** sunucuda `sudo systemctl restart nginx`, sonra `ss -ltn` ile dinlenen adresi kontrol edin.
- **`yukselt` port denetimi (docker; v0.1.0 ve v0.2.0 etkilenir):** `yukselt` o anki port değerini denetlemeden uyguluyordu; port doluysa yedek ve compose yazıldıktan sonra konteyner başlamıyor ve **servis kapalı kalıyordu**. Artık `kur` ile aynı denetim (dolu ya da başka uygulamaya kayıtlı port) hiçbir şeye dokunmadan reddeder. Etkilenmiş sunucuda: eski sürüm ve eski portla `kur`.
- `release-publish.sh` 6) indeks adımı `index-publish.sh`'e `--yes` geçirir (betiğin başındaki y/N zaten yayın onayı; ikinci onay etkileşimsiz pencerede düşüyordu). Yeniden çalıştırma komutu ve `--dry-run` planı da `--yes` gösterir. Gerçek `index-publish.sh` ile **denenmedi**.

### Değişti
- `scripts/release-publish.sh`: Release ve özet doğrulamasından sonra imzalı paket indeksini günceller (`SSHPOCKET_INDEX_DIR/scripts/index-publish.sh`, `--dry-run` listesinde 6. adım); indeks hatası yayımlanmış Release'i geçersiz kılmaz, betik tek başına yeniden çalıştırılabilir. Normal sürümde `components.lock` PR'ı gerekmez. Yayın betiği değişikliği; paket eylemleri değişmez. `index-publish.sh` henüz yok: testler sahte betikle yapıldı, gerçek betikle **denenmedi**.

## [0.2.0] - 2026-11-15

Birleştirme sürümü: eski `utility` paketi (saat dilimi, LANG, NTP; v0.1.0–v0.1.2, geçmişi [docs/utility-gecmis.md](docs/utility-gecmis.md)) bu pakete taşındı ve paket kimliği **`utility`** oldu (repo adı henüz `kurulum`). Yayınlandı (2026-11-15).

### Değişti (UYUMSUZ: KeyLab/sshpocket tarafı uyarlanmalı)
- Paket kimliği `kurulum` → `utility`; arşiv `utility-0.2.0.tar.gz`. Sonuç satırı önekleri `utility.*`: kurulum eylemlerinin çıktısı artık `SSHPOCKET_RESULT utility.kur …` (eskiden `kurulum.kur`). `inventory_group` `utility` (eskiden `kurulum`).
- Kurulum eylemlerinden `durum` → **`kurulum_durum`**, `preview` → **`kurulum_onizle`** (adlar utility'nin `durum`/`preview` eylemleriyle çakıştığı için); `kur`/`yukselt`/`kaldir` ön koşulu `kurulum_onizle`. Playbooklar `playbooks/kurulum_durum.yml`, `playbooks/kurulum_onizle.yml`.
- Profiller: `debian-13` **supported** (utility eylemleri Debian 13.7'de gerçek VM'de denendi); kurulum eylemleri Debian 13'te hâlâ planned (ön kontrol durur).
- `ansible.cfg`: `deprecation_warnings = True` (kurulum'unki seçildi); CI ve testler iki paketin birleşimini kapsar.

### Eklendi
- `utility` eylemleri **aynen** taşındı: `durum`, `preview`, `apply`, `geri_yukle` (playbooklar, roller, `component.json` eylem nesneleri ve 7 değişken utility v0.1.2 ile bire bir aynı; `utility/durum` kimliği, anahtarları ve sırası korunur, bayt karşılaştırmasıyla ve `lab-utility.bats` testiyle sınandı).
- **`ntp_durum`** (salt okunur, sudo yok): etkin zaman hizmetleri (`hizmetler=chrony+systemd-timesyncd`…), chrony/senkron/ofset/kaynak bilgisi, `yonetilen_kaynak`, `proxmox=evet|hayir`.
- **`ntp_ayarla`** (`preview` ön koşul, `yes-no`): yalnızca NTP (+ saat adımlama); saat dilimi ve locale'a dokunmaz; yedek alır; Proxmox'ta `--check` dahil reddeder. `systemd-timesyncd` kapatılmaz.
- Docs: [docs/saat-dil-ntp.md](docs/saat-dil-ntp.md) (eski utility README'si); VM turu kayıtları (sonradan depodan çıkarıldı).
- Testler: `test/backup.bats`, `test/clock.bats` (utility birim testleri), `test/e2e/lab-utility.bats` (LAB, 33 test: 27 utility + durum anahtar sırası + 5 NTP eylemi), kendi LAB'ı `test/e2e/utility-lab/` (port 2224; kurulum LAB'ı `test/e2e/lab/` port 2225). Release testleri artık kimliği `component.json`'dan okur.

### Denenmedi
- Birleştirilmiş paketin **gerçek VM'de** çalışması (yalnızca LAB: Ubuntu 26.04 arm64 konteyner); `ntp_durum` ve `ntp_ayarla` gerçek VM'de; chrony ile `systemd-timesyncd`'nin Ubuntu 26.04'te birlikte etkin olduğu durum; sshpocket/KeyLab'ın yeni eylem adlarıyla ve `utility.*` önekiyle çağrılması; kurulum eylemlerinin Debian 13'te (planned).
- Kurulum tarafının v0.1.0 "Denenmedi" listesi (V01–V05 gerçek VM, hardening'li tur, native Redis yeni parola, amd64 LAB dışı yollar vb.) aynen geçerli.

## [0.1.0] - 2026-11-06

İlk sürüm. Yalnızca **Ubuntu 26.04** supported; Debian 13 planned (denenmedi). **Dürüst not:** sürüm, gerçek VM turu tamamlanmadan çıkarıldı (karar kullanıcıda). V01–V05 düzeltmeleri (native Redis preview, kaldır sonrası ortak .env, apt indeks toparlama, saat sapması uyarısı, nginx healthcheck) gerçek VM'de **doğrulanmadı**, yalnızca LAB'da sınandı; hardening'li iki sıralı VM turu, Debian 13 ve amd64 LAB dışı yollar da denenmedi (aşağıda "Denenmedi").

### Eklendi
- Eylemler: `durum` (salt okunur), `preview` (`--check --diff`), `kur` (`yes-no`, `preview` ön koşul), `yukselt` (`type-server-name`, `preview` ön koşul), `kaldir` (`yes-no`).
- Yazılımlar: Docker taban (resmi apt deposu, anahtarı pakette, parmak izi sabit; yedek `docker.io`), nginx, MariaDB, Redis; her biri native (apt) ya da Docker (compose) modunda.
- Ana klasör: sunucuda `/etc/kurulum/ana` ve `<ana>/.kurulum` işareti gerçek kaynaktır; yerel değer farklıysa değiştiren eylemler durur. Yol kuralları, tmpfs ve boş yer denetimi.
- Docker uygulamaları: `compose.yml` şablondan (`docker compose config` ile doğrulanır), bind-mount veri, sabit imaj etiketi (küratörlü liste; `latest` yok), `127.0.0.1` varsayılan yayın, ortak Docker ağı.
- Gizli değerler sunucuda üretilir, `<ana>/<yazılım>/.env` 0600, `no_log`; sonuç satırları parola yazmaz.
- Port çakışması denetimi (`ss` + işaret dosyası, boş port önerisi), tek mod kuralı, yönetilmeyen paket koruması, sunucuda `flock` ile eşzamanlı koşu kilidi.
- Yükseltme: döküm/yedek (0700/0600) sonra yeni imaj; geri düşürme reddedilir. Kaldır: veri, `.env` ve compose.yml kalır; `apt purge` ve `compose down -v` yok (statik testle denetlenir).
- `kurulum_dis_erisim=true`: ufw'ye yazılmaz, `hardening_ufw_extra_allow_host` önerisi gösterilir.
- Profiller: `ubuntu-26.04` supported (LAB + kısmi gerçek VM turu; hardening'li tur denenmedi), `debian-13` planned (denenmedi).
- Release araçları utility'den alındı; LAB e2e (`test/e2e/lab-docker.bats`, `lab-native.bats`), statik denetim, tutarlılık betiği.

### Denendi
- LAB (Colima + systemd'li `ubuntu:26.04` **arm64** konteyneri, iç içe Docker 29.9.3 / Compose 5.7): `bats test/e2e/lab-docker.bats` **20/20**, `bats test/e2e/lab-native.bats` **10/10**. Kapsam: Docker taban (resmi apt deposu) kurulumu ve ikinci kur `changed=0`; nginx/MariaDB/Redis docker ve native kur, ikinci kur `changed=0`; `preview` dosya özetini değiştirmez; **yükseltme** (MariaDB 10.11.19→11.4.13 tablo verisi duruyor, Redis 7.2.17→7.4.12 anahtar duruyor, nginx 1.30.6→1.31.8 web kökü yedeği); geri düşürme ve sessiz sürüm değişimi reddedilir; kaldır veriyi/.env'i bırakır ve yeniden kur aynı veriyi bulur; port çakışması, tek mod, yönetilmeyen paket, dolu 80 portu, ana klasör uyuşmazlığı, yasak yollar, eşzamanlı koşu kilidi; **parola sızıntısı**: üretilen parolalar hiçbir koşu ekranında (`-v` dahil) ve sonuç satırında yok.
- `test/test_static.sh`: `down -v`, `purge`, `latest`, adlandırılmış volume, ufw yazımı, docker grubu, docker.sock, privileged desenleri yok; Docker anahtar parmak izi beklenen değer.
- Docker resmi apt deposunun Debian 13 (`trixie`) için varlığı ve `docker-ce` adayı `apt -s` ile görüldü; **gerçek kurulum denenmedi**.

- Gerçek VM (ubuntutest, Ubuntu 26.04 **amd64**, hardening'siz, doğrudan playbook, `sudo.ws`; koordinatörün bildirdiği sonuçlar): `durum` (temiz VM); Docker taban preview/kur (docker-ce 29.9.3, Compose v5.7.0, resmi depo `resolute`, anahtar paketten) ve ikinci kur `changed=0`; **docker modu**: nginx, MariaDB 10.11.19, Redis 7.2.17 kur, ikinci kur `changed=0`, parola sızıntı testi **0 eşleşme** (MariaDB ve Redis), **yükseltme** MariaDB 10.11.19→11.4.13 (dump alındı, veri `42` duruyor), Redis 7.2.17→7.4.12 (SAVE + veri kopyası, anahtar duruyor), nginx 1.30.6→1.31.8 (yedek, 200); yükseltme sonrası kur `changed=0`; **kaldır** üçü için (konteyner gitti, 3306/6379/8080 boş, `compose.yml`/`data`/`yedek`/`.env` kaldı, `kaldirilan` kaydı; ikinci kaldır `changed=0`), Redis kaldır + yeniden kur (veri ve parola korundu); **native modlar** nginx (nginx 1.28.3, `127.0.0.1:8080`, 200, varsayılan site devre dışı), MariaDB (11.8.6, root unix_socket, `99-kurulum.cnf`, veri yazıldı) ve Redis (8.0.5, `NOAUTH`, `SET/GET`; parola eski docker `.env`'den yeniden kullanıldı, yani **native Redis'te yeni parola üretimi VM'de denenmedi**) kur + ikinci kur `changed=0`; native Redis `preview` bu turda düştü (V01, düzeltildi, VM'de yeniden denenmedi). Hiçbir koşuda `[WARNING]` çıkmadı. Kaldır sonrası ara durumda `kaldirilan` kaydı ve `data/` doğrulandı (MariaDB/nginx/Redis için koordinatör raporu).

### Düzeltilen (V04: yeniden çalıştırmada toparlanma, V05: saat sapması)
- **V04:** depo/indeks bayat ya da boşsa `kur` kendini toparlamıyordu. Gerçek VM'de ilk `kur` Docker deposunu ekledi ama `apt update` saat sapmasıyla düştü; yeniden çalıştırmada depo görevi "değişmedi" olduğundan indeks güncellemesi atlandı ve `No package matching 'docker-ce'` ile düştü. Artık `docker-ce`/`docker.io`/`nginx`/`mariadb-server`/`redis-server` için `apt-cache policy` adayı yoksa indeks yenilenir (salt okunur sorgu, `--check`'te de çalışır; `--check`'te indeks yenilenmediğinden paket görevi atlanır). LAB'da (`test/e2e/lab-apt.bats`): indeks boşken native nginx/MariaDB/Redis ve "depo zaten ekli, docker-ce yok" Docker taban `kur` kendini toparladı. **Mutasyonla sınandı:** toparlama görevi devre dışı bırakılınca 3 test kırmızı oldu.
- **V05:** ön kontrol sunucu ve kontrol makinesi saatini karşılaştırır; fark `kurulum_saat_esigi_sn` (3600 sn) üstündeyse GERİDE/İLERİDE ve fark miktarıyla net **UYARI** + çözüm (`sudo date -u -s @<epoch>` ya da `chronyc makestep`, utility paketi NTP'yi yönetir) yazar. Koşuyu durdurmaz, hiçbir şey yazmaz, `--check`'te de çalışır; `durum` da `date_time` toplar. LAB'da sunucu saati **değiştirilmeden** yalnızca python sürecine `libfaketime` (-13 gün) verilerek sınandı.

### Düzeltilen (V02: kaldır sonrası ortak .env)
- `kaldir`, ortak `<ana>/.env`'deki o yazılımın bağlantı anahtarlarını (`<YZ>_HOST`, `_PORT`, `_HOST_PORT`) siler; önceden kaldırılmış servisin anahtarları kalıyor ve tüketiciler silinmiş servisi arıyordu. Gizli `.env` (parola) ve veri silinmez. Testle denetlenir (docker ve native). README'ye mod farkları ve "modlar arası veri taşıma yok" notu eklendi (V03).

### Düzeltilen (VM turu: V01-REDIS-NATIVE-PREVIEW ve nginx healthcheck)
- **Redis native `preview` temiz sunucuda düşüyordu** (`Destination /etc/redis/redis.conf does not exist`): `--check`'te apt paketi kurmaz, `lineinfile` olmayan dosyaya yazamaz (artık `<ana>/redis/.env` bulunduğunda, örn. kaldırılmış Redis sonrası). Menüde `kur` `preview` ön koşuludur, bu yüzden temiz sunucuda native Redis menüden kurulamazdı. nginx'teki kalıp Redis'e de eklendi.
- Yeni `test/e2e/lab-preview.bats`: her yazılım x mod için temiz sunucuda `preview` başarılı ve sunucuya yazmaz (dosya özeti, paket ve konteyner sayısı aynı). **Mutasyonla sınandı:** düzeltme geri alınınca "artık .env varken redis native preview" testi VM'deki hatayla kırmızı oldu. Not: temiz LAB'da (artık `.env` yokken) hata görünmezdi; önceki LAB testleri bu yüzden kaçırmıştı.
- nginx docker modunda healthcheck eklendi (mariadb/redis ile tutarlı); "Wait until healthy" artık nginx'te de gerçek sağlığı bekler. Mevcut nginx docker kurulumlarında bir sonraki `kur` compose.yml değişince konteyneri yeniden oluşturur (kısa kesinti).

### Düzeltilen (VM turu ve uyarı taraması)
- `env_dosyalari`: `include_role`'u döngüye sokmak iç döngülerin `item`ini gölgeliyordu (`[WARNING]: The variable 'item' is already in use`); döngü iki ayrı göreve çevrildi. Tüm koşuların çıktısında `[WARNING]`/`[DEPRECATION WARNING]` olmaması artık bats testidir; `ansible.cfg`'de `deprecation_warnings` açıldı.
- "Wait until healthy" görevi `shell` yerine `command`; yalnızca yükselt'te çalışan yedek/pull görevlerine `--check` koruması.
- `docs/vm-turu.md`: glob'lu yedek doğrulaması ve parola sızıntı kontrolü komutları (yetkisiz kabuk glob'u, `ssh -t` ile stdin) düzeltildi; `durum` için `--ask-become-pass` açıkça yazıldı.

### Düzeltilen (LAB'da bulundu)
- Yarım kalan koşu (örn. port çakışması) sunucuda yalnız `/etc/kurulum/ana` bırakıp işareti yazmıyordu; sonraki koşular "işaret yok" diye kilitleniyordu. İlk işaret artık ana klasörle birlikte yazılır.

### Denenmedi
- **Gerçek VM'de saat sapması senaryosu bir kez yaşandı (snapshot dönüşünde saat 13 gün geride); V04 ve V05 düzeltmeleri gerçek VM'de henüz denenmedi** (yalnızca LAB, faketime ile); gerçek saat değişimiyle uyarı VM'de görülmedi.
- Gerçek VM'de hardening'li iki sıralı tur (`/tmp` noexec, `docker pull`, ufw/AppArmor etkileşimi); debiantest ve Debian 13 (profil `planned` kalır; v0.1.0 yalnızca Ubuntu 26.04 için); native Redis'te yeni parola üretimi ve sızıntı testi; düzeltilmiş native Redis `preview`'ın VM'de yeniden denenmesi (konteyner dahil); amd64; sshpocket menüsünden uçtan uca; `kurulum_docker_kaynak=dagitim` (docker.io) yolu; `/tmp` noexec ile MariaDB/nginx/`docker pull`; AppArmor enforce ile native MariaDB; `DOCKER-USER` ile ufw kısıtlama; `kurulum_<yz>_imaj_ozel` ile listede olmayan sürüm; snap Docker algılaması (kodda var, test edilmedi).
