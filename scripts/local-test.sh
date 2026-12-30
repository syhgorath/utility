#!/usr/bin/env bash
# local-test.sh - push'tan önce yerel kontrol (GitArc "Test" düğmesi ya da elle): quick | full
#   full, CI'ın 'sozlesme' işidir. KeyLab doğrulayıcısı yalnız CI'da koşar; ansible-lint kurulu değilse atlanır ve yazılır.
set -euo pipefail
cd "$(dirname "$0")/.."
die() { echo "HATA: $*" >&2; exit 1; }
KIP="${1:-quick}"
case "$KIP" in quick|full) ;; *) die "kullanım: $0 quick|full" ;; esac
LOG=$(mktemp -d); trap 'rm -rf "$LOG"' EXIT
ADLAR=()
basla() { # ad komut...: arka planda koşar, çıktısı bitince gösterilir
    local ad="$1" n=${#ADLAR[@]}; shift; ADLAR+=("$ad")
    ( if "$@" >"$LOG/$n" 2>&1 </dev/null; then echo "✓ $ad (${SECONDS} sn)"; else echo "::step::✖ $ad"; : > "$LOG/$n.dustu"; fi ) &
}
bitir() {
    local n dusen=0; wait
    for n in "${!ADLAR[@]}"; do
        [ -f "$LOG/$n.dustu" ] || continue
        dusen=$((dusen + 1)); echo; echo "===== DÜŞTÜ: ${ADLAR[$n]}"; { grep -nE -- '--- FAIL|^FAIL|_test\.go:[0-9]+|FAIL |^not ok|^✖|HATA|rror' "$LOG/$n" || true; } | head -40; echo "----- son satırlar"; tail -40 "$LOG/$n"
    done
    [ "$dusen" = 0 ] || { echo; echo "HATA: $dusen grup düştü" >&2; exit 1; }
    echo "✓ Hepsi geçti (${SECONDS} sn)"
}
ANA=$(git worktree list --porcelain | sed -n '1s/^worktree //p')   # ana kopya: yalıtılmış klasörde kurulu araçlar oradan kullanılır


sozlesme() { python3 -I tools/validate/component_validate.py . --strict --unsigned && python3 -I scripts/check-consistency.py; }
vendored() {
    local f want have
    for f in component_validate.py component_manifest.py; do
        want=$(grep -F "\`$f\`" tools/validate/VENDORED.md | grep -o '[0-9a-f]\{64\}')
        have=$(python3 -I -c 'import hashlib, sys; print(hashlib.sha256(open(sys.argv[1], "rb").read()).hexdigest())' "tools/validate/$f")
        [ "$want" = "$have" ] || { echo "HATA: $f VENDORED.md'deki özetle aynı değil"; return 1; }
    done
}
betik() { local f; for f in scripts/*.sh test/*.sh test/e2e/lab/*.sh; do bash -n "$f" || return 1; done; shellcheck scripts/*.sh test/e2e/lab/*.sh; }
sozdizimi() { local p; for p in playbooks/*.yml; do ansible-playbook --syntax-check -i test/inventory-local.yml "$p" || return 1; done; }

if [ "$KIP" = full ]; then
    # .venv taşınmış/silinmiş bir Python'a bağlı kalmış olabilir: var mı diye değil, ÇALIŞIYOR mu diye bakılır (TEST_VENV ile başka yol verilebilir)
    for v in "${TEST_VENV:-}" "$PWD/.venv" "$ANA/.venv"; do if [ -n "$v" ] && "$v/bin/ansible-playbook" --version >/dev/null 2>&1; then VENV="$v"; break; fi; done
    if [ -z "${VENV:-}" ]; then
        # python3 paketin desteklemediği yeni bir sürüm olabilir (component.json: >=3.12,<3.15): uygun olanı öner
        PYV=""; for v in python3.14 python3.13 python3.12; do if command -v "$v" >/dev/null; then PYV="$v"; break; fi; done
        die "çalışan bir .venv yok ($ANA/.venv eksik, bozuk ya da desteklenmeyen Python'la kurulmuş). Kurulum: cd $ANA && ${PYV:-python3.14} -m venv --clear .venv && .venv/bin/pip install --require-hashes -r requirements.txt"
    fi
    export PATH="$VENV/bin:$PATH"
    command -v bats >/dev/null || die "bats yok (brew install bats-core)"
fi
echo "::step::utility $KIP testi: gruplar paralel koşuyor"
basla "sözleşme ve tutarlılık" sozlesme
basla "vendored doğrulayıcı özetleri" vendored
basla "statik desenler" bash test/test_static.sh
if command -v shellcheck >/dev/null; then basla "betikler (shellcheck)" betik; else echo "::step::shellcheck kurulu değil: betik denetimi ATLANDI"; fi
if [ "$KIP" = full ]; then
    basla "playbook sözdizimi" sozdizimi
    for b in backup clock duvar proxy_yonetim pihole_ag; do basla "birim: $b" bats "test/$b.bats"; done
    basla "yayın betiği: release.sh" bash test/test_release_script.sh
    basla "yayın betiği: release-publish.sh" bash test/test_release_publish.sh
    basla "yayın betiği: release-gitarc.sh" bash test/test_release_gitarc.sh
    if command -v ansible-lint >/dev/null; then basla "ansible-lint" python3 -I scripts/ansible-lint-ci.py; else echo "::step::ansible-lint kurulu değil: ATLANDI (CI'da koşar)"; fi
fi
bitir
