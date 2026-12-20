#!/usr/bin/env python3
"""ansible-lint'i çalıştırır; yalnız bilinen yanlış alarmı eler.

Roller ortak görevleri "{{ playbook_dir }}/../roles/<rol>/..." ile çağırır. Lint bu yolu çağıran rolün altında arar
(roles/A/roles/B/...) ve "load-failure" verir; bu kural ayarla kapatılamaz. Satır YALNIZ gerçek dosya (roles/B/...)
varsa elenir: yazım hatalı ya da silinmiş bir include yine hata sayılır. Gerçek dosyalar ayrıca denetlenir.
"""
import os
import re
import subprocess
import sys

YANLIS_ALARM = re.compile(r"^roles/[^/]+/(roles/\S+?):\d+: load-failure\[filenotfounderror\]")


def main() -> int:
    kok = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    r = subprocess.run(["ansible-lint", "--offline", "-p"], cwd=kok, capture_output=True, text=True,
                       stdin=subprocess.DEVNULL)
    satirlar = [s for s in r.stdout.splitlines() if s.strip()]
    kalan = []
    for s in satirlar:
        m = YANLIS_ALARM.match(s)
        if not (m and os.path.isfile(os.path.join(kok, m.group(1)))):
            kalan.append(s)
    # 0 = temiz, 2 = bulgu var; başka kod ya da bulgusuz 2 = lint'in kendisi çalışmadı
    if r.returncode not in (0, 2) or (r.returncode == 2 and not satirlar):
        print(r.stderr[-4000:], file=sys.stderr)
        print(f"HATA: ansible-lint çalışmadı (çıkış kodu {r.returncode})", file=sys.stderr)
        return 1
    if kalan:
        print("\n".join(kalan))
        print(f"HATA: {len(kalan)} ansible-lint bulgusu", file=sys.stderr)
        return 1
    print(f"ansible-lint temiz ({len(satirlar)} bilinen yol uyarısı elendi)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
