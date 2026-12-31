#!/usr/bin/env bash
# release-publish.sh (linux-hardening'den uyarlandı) - release.sh'in ÖNCESİNİ ve SONRASINI yapar (bakımcı aracı, yerelde çalışır): kontroller, etiket, paket+imza (release.sh), GitHub Release, yüklenen
# dosyaların özet doğrulaması ve components.lock'a yazılacak bilgilerin yazdırılması.
#
#   PAKET_SIGNING_KEY=~/.ssh/<anahtar> scripts/release-publish.sh --dry-run     # ne yapacağını gösterir, HİÇBİR ŞEY yapmaz
#   PAKET_SIGNING_KEY=~/.ssh/<anahtar> scripts/release-publish.sh                # onay ister, sonra etiketler, imzalar, Release açar
#   --yes (onay sorma), --no-ci-check (main CI kontrolünü atla: önerilmez)
#
# Release doğrulandıktan sonra imzalı paket indeksi güncellenir (6): SSHPOCKET_INDEX_DIR (varsayılan ~/Developer/sshpocket-index) altındaki scripts/index-publish.sh.
# Buradaki y/N zaten yayın onayıdır: indeks betiğine --yes geçilir (ikinci onay etkileşimsiz pencerede düşerdi).
# İndeks hatası yayımlanmış Release'i geçersiz kılmaz; index-publish.sh tek başına yeniden çalıştırılabilir.
# Özel imza anahtarı ASLA repoya, CI'a veya sohbete konmaz; yalnızca release.sh'e PAKET_SIGNING_KEY ile aktarılır. components.lock sshpocket reposundadır: bu betik ona DOKUNMAZ,
# yalnızca yazılacak SHA-256 ve imzalayıcı satırını yazdırır. Ayrıntı: README.md "Sürüm yayını".
set -euo pipefail
cd "$(dirname "$0")/.."

die() { echo "HATA: $*" >&2; exit 1; }
DRY=0; YES=0; NOCI=0
for a in "$@"; do
    case "$a" in
        --dry-run) DRY=1 ;;
        --yes) YES=1 ;;
        --no-ci-check) NOCI=1 ;;
        -h|--help) sed -n 2,10p "$0"; exit 0 ;;
        *) die "bilinmeyen bağımsız değişken: $a (kullanım: --dry-run, --yes, --no-ci-check)" ;;
    esac
done
command -v git >/dev/null || die "git yok"
command -v gh >/dev/null || die "gh (GitHub CLI) yok"

VERSION=$(tr -d '[:space:]' < VERSION)
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "VERSION geçersiz: '$VERSION'"
TAG="v$VERSION"
ID=$(python3 -I -c 'import json; print(json.load(open("component.json"))["id"])')
ARCHIVE="dist/$ID-$VERSION.tar.gz"
# Bu paketin istediği asgari KeyLab sürümü: imzalı indekse yazılır, daha eski KeyLab bu paket sürümünü ÖNERMEZ. Bildirime yeni alan/eylem türü eklenince artırın.
MIN_KEYLAB="4.0.17"
SUMOF() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }

[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ] || die "main dalında değilsiniz"
[ -z "$(git status --porcelain)" ] || die "çalışma alanı temiz değil (commit edilmemiş değişiklik var)"
git fetch -q origin main --tags || die "git fetch başarısız"
HEAD_SHA=$(git rev-parse HEAD)
[ "$HEAD_SHA" = "$(git rev-parse origin/main)" ] || die "HEAD origin/main ile aynı değil (önce: git pull)"
grep -q "^## \[$VERSION\]" CHANGELOG.md || die "CHANGELOG.md içinde [$VERSION] başlığı yok"

if gh release view "$TAG" >/dev/null 2>&1; then die "GitHub Release $TAG zaten var"; fi
if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
    [ "$(git rev-list -n1 "$TAG")" = "$HEAD_SHA" ] || die "yerel $TAG etiketi şu anki commit'i göstermiyor"
fi
if git ls-remote --exit-code --tags origin "refs/tags/$TAG" >/dev/null 2>&1; then
    [ "$(git ls-remote origin "refs/tags/$TAG^{}" | cut -f1)" = "$HEAD_SHA" ] || die "uzaktaki $TAG etiketi şu anki commit'i göstermiyor"
fi

# İndeks betiği Release'ten SONRA çağrılır; yokluğunu etiket atılmadan ÖNCE yakala
INDEX_PUBLISH="${SSHPOCKET_INDEX_DIR:-$HOME/Developer/sshpocket-index}/scripts/index-publish.sh"
[ -x "$INDEX_PUBLISH" ] || die "index-publish.sh bulunamadı ($INDEX_PUBLISH); SSHPOCKET_INDEX_DIR ayarlayın"

# release.sh'in tutarlılık denetimini ETİKET ATILMADAN ÖNCE de yap: etiket itildikten sonra release.sh başarısız olursa etiket Release'siz kalırdı
python3 -I scripts/check-consistency.py >/dev/null 2>&1 || die "scripts/check-consistency.py başarısız; bulguyu görmek için: python3 -I scripts/check-consistency.py"
python3 -I tools/validate/component_validate.py . --strict --unsigned >/dev/null 2>&1 || die "doğrulayıcı --strict başarısız; bulguyu görmek için: python3 -I tools/validate/component_validate.py . --strict --unsigned"

if [ "$NOCI" = 0 ]; then
    CI=$(gh run list --branch main --limit 1 --json status,conclusion,headSha --jq '.[0] | "\(.status) \(.conclusion) \(.headSha)"') || die "gh run list başarısız"
    [ "$CI" = "completed success $HEAD_SHA" ] || die "main CI yeşil değil ya da şu anki commit'e ait değil: '$CI' (beklenen: completed success $HEAD_SHA)"
fi

# Sürüm notları: CHANGELOG.md'deki [VERSION] bölümü
NOTES=$(mktemp)
trap 'rm -f "$NOTES"' EXIT
awk -v v="$VERSION" '$0 ~ "^## \\[" v "\\]" {f=1; next} /^## \[/ {f=0} f' CHANGELOG.md | sed '/./,$!d' > "$NOTES"
[ -s "$NOTES" ] || die "CHANGELOG.md [$VERSION] bölümü boş"

echo "Sürüm: $TAG (commit ${HEAD_SHA:0:7})"
echo "Yapılacaklar:"
echo "  1) git tag -a $TAG -m \"$ID $VERSION\" && git push origin $TAG"
echo "  2) scripts/release.sh  (paket + imza + kendi doğrulaması)"
echo "  3) gh release create $TAG $ARCHIVE $ARCHIVE.sig --title $TAG --notes-file <CHANGELOG [$VERSION] bölümü, $(wc -l < "$NOTES" | tr -d ' ') satır>"
echo "  4) yüklenen dosyaların SHA-256 özetini yerel dosyalarla karşılaştır"
echo "  5) SHA-256 ve imzalayıcı satırını yazdır (bilgi; normal sürümde components.lock PR'ı GEREKMEZ, indeks halleder)"
echo "  6) indeks: $INDEX_PUBLISH $ID $VERSION <sahip/depo> --archive $ARCHIVE --sig $ARCHIVE.sig --yes --requires-sshpocket $MIN_KEYLAB  (yerel commit; push sizde)"
if [ "$DRY" = 1 ]; then echo "[dry-run] hiçbir şey yapılmadı."; exit 0; fi
if [ "$YES" = 0 ]; then
    read -r -p "Devam edilsin mi? (etiket itilir, Release yayımlanır) [y/N] " ans </dev/tty || ans=""
    [ "$ans" = "y" ] || [ "$ans" = "Y" ] || die "iptal edildi"
fi

# Süreli koşuda (release-gitarc.sh) vakit azaldıysa etiketten ÖNCE dur: yarım yayın kalmasın
if [ -n "${RELEASE_DEADLINE:-}" ] && [ "$(date +%s)" -gt "$RELEASE_DEADLINE" ]; then die "kalan süre yayını bitirmeye yetmeyebilir; etiket atılmadı, hiçbir şey yayımlanmadı. Yeniden deneyin ya da terminalde release-publish.sh çalıştırın"; fi
if ! git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
    git tag -a "$TAG" -m "$ID $VERSION"
fi
git push origin "$TAG"

OUT=$(mktemp)
trap 'rm -f "$NOTES" "$OUT"' EXIT
scripts/release.sh | tee "$OUT"
[ -f "$ARCHIVE" ] || die "release.sh paket üretmedi"
[ -f "$ARCHIVE.sig" ] || die "release.sh imza üretmedi"

gh release create "$TAG" "$ARCHIVE" "$ARCHIVE.sig" --title "$TAG" --notes-file "$NOTES" --verify-tag

# Yüklenenlerin özeti yerelle AYNI olmalı
REPO=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
REMOTE=$(gh api "repos/$REPO/releases/tags/$TAG" --jq '.assets[] | "\(.name) \(.digest)"') || die "Release varlıkları okunamadı"
for f in "$ARCHIVE" "$ARCHIVE.sig"; do
    want="sha256:$(SUMOF "$f")"
    got=$(printf '%s\n' "$REMOTE" | awk -v n="$(basename "$f")" '$1 == n {print $2}')
    [ -n "$got" ] || die "Release'te $(basename "$f") yok"
    [ "$got" = "$want" ] || die "$(basename "$f") özeti uyuşmuyor: Release=$got yerel=$want"
done

# 6) indeks: Release doğrulandıktan sonra (indeks hatası Release'i geçersiz kılmaz)
INDEX_OK=1
if ! "$INDEX_PUBLISH" "$ID" "$VERSION" "$REPO" --archive "$ARCHIVE" --sig "$ARCHIVE.sig" --yes --requires-sshpocket "$MIN_KEYLAB"; then
    INDEX_OK=0
    echo "" >&2
    echo "UYARI: Release yayımlandı ama indeks güncellenemedi. Release geçerlidir; index-publish.sh tek başına yeniden çalıştırılabilir:" >&2
    echo "  $INDEX_PUBLISH $ID $VERSION $REPO --archive $ARCHIVE --sig $ARCHIVE.sig --yes --requires-sshpocket $MIN_KEYLAB" >&2
fi
echo ""
if [ "$INDEX_OK" = 1 ]; then
    echo "✅ $TAG yayımlandı, yüklenen dosyaların özeti yerelle aynı ve indeks güncellendi (indeks deposunda yerel commit var; push sizde)."
else
    echo "✅ $TAG yayımlandı ve yüklenen dosyaların özeti yerelle aynı (indeks güncellenemedi: yukarıdaki UYARI'ya bakın)."
fi
echo "Bilgi (normal sürümde components.lock PR'ı GEREKMEZ, indeks halleder): sürüm $VERSION, SHA-256 $(SUMOF "$ARCHIVE")"
grep -E '^  .* namespaces=' "$OUT" || true
[ "$INDEX_OK" = 1 ] || exit 1
