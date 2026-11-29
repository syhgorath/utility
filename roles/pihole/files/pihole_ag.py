#!/usr/bin/env python3
"""Pi-hole için sunucunun ağ durumu. SALT OKUNUR: yalnız "ip -4 -o addr show", "ip -4 -o route show default" ve "ss -lntuH" koşar.

Kullanım:  python3 -I - '{"bagli": "<adres ya da boş>"}'   Çıktı (JSON):
  hata      okunamadıysa nedeni (diğer alanlar null), yoksa ""
  adres     DNS'in yayınlanacağı yerel IPv4: varsayılan rotanın arayüzündeki RFC1918 adresi (yoksa null)
  genel     herhangi bir arayüzdeki genel (internette yönlendirilebilir) IPv4 adresleri
  dhcp      "bagli" (yoksa "adres") adresi: "dhcp" (süreli/dynamic) | "sabit" | "unknown" (adres arayüzlerde yok)
  dolu53    "adres"te 53 numaralı portu kapatan dinleyiciler ("tcp 0.0.0.0:53" gibi). 127.0.0.53 (systemd-resolved) sayılmaz.
NOT: yönlendiricide rezervasyonlu (sabit) DHCP kirası da sunucuda "dhcp" görünür.
"""
import ipaddress
import json
import os
import shutil
import subprocess
import sys

SBIN = "/usr/local/sbin:/usr/sbin:/sbin"
# "yerel" adres yalnız RFC1918: CGNAT (100.64/10) sağlayıcı ağıdır, orada DNS açmak başka abonelere açmak demektir
YEREL = tuple(ipaddress.IPv4Network(n) for n in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"))


def komut(argv, ek_yol):
    yol = shutil.which(argv[0], path=os.environ.get("PATH", "") + os.pathsep + ek_yol)
    if yol is None:
        raise ValueError(f"{argv[0]} komutu yok")
    try:
        r = subprocess.run([yol] + argv[1:], capture_output=True, text=True, timeout=30, env=dict(os.environ, LC_ALL="C"))
    except (OSError, subprocess.SubprocessError) as e:
        raise ValueError(f"{argv[0]} çalıştırılamadı: {type(e).__name__}") from e
    if r.returncode != 0:
        raise ValueError(f"{argv[0]} hata verdi")
    return r.stdout


def adresler(metin):
    """[(arayüz, adres, dinamik mi)]"""
    sonuc = []
    for satir in metin.splitlines():
        alan = satir.split()
        if not alan:
            continue
        if "inet" not in alan or alan.index("inet") + 1 >= len(alan) or len(alan) < 2:
            raise ValueError("anlaşılmayan ip çıktısı")
        try:
            a = ipaddress.IPv4Address(alan[alan.index("inet") + 1].split("/")[0])
        except ValueError as e:
            raise ValueError("anlaşılmayan adres") from e
        sonuc.append((alan[1].split("@")[0], a, "dynamic" in alan))
    if not sonuc:
        raise ValueError("hiç adres okunamadı")
    return sonuc


def varsayilan(metin):
    """En düşük metrikli varsayılan rotanın (arayüz, istenen kaynak adres ya da None) ikilisi."""
    rotalar = []
    for satir in metin.splitlines():
        alan = satir.split()
        if not alan or alan[0] != "default" or "dev" not in alan:
            continue
        deger = lambda ad: alan[alan.index(ad) + 1] if ad in alan and alan.index(ad) + 1 < len(alan) else None
        metrik = deger("metric")
        rotalar.append((int(metrik) if metrik and metrik.isdigit() else 0, deger("dev"), deger("src")))
    if not rotalar:
        return None, None
    _, dev, src = sorted(rotalar, key=lambda r: r[0])[0]
    return dev, src


def dolu(metin, adres):
    """adres:53'ü kapatan dinleyiciler: aynı adres ya da tüm IPv4 adresleri (0.0.0.0, çift yığın *)."""
    sonuc = []
    for satir in metin.splitlines():
        alan = satir.split()
        if len(alan) < 5:
            continue
        yer, _, port = alan[4].rpartition(":")
        yer = yer.split("%")[0].strip("[]")
        if port == "53" and yer in (adres, "0.0.0.0", "*"):
            sonuc.append(f"{alan[0]} {alan[4]}")
    return sorted(set(sonuc))


def oku(bagli="", ek_yol=SBIN):
    bos = {"hata": "", "adres": None, "genel": None, "dhcp": "unknown", "dolu53": None}
    try:
        liste = adresler(komut(["ip", "-4", "-o", "addr", "show"], ek_yol))
        dev, src = varsayilan(komut(["ip", "-4", "-o", "route", "show", "default"], ek_yol))
        dinleyen = komut(["ss", "-lntuH"], ek_yol)
    except ValueError as e:
        return dict(bos, hata=str(e))
    bos["genel"] = sorted({str(a) for _, a, _ in liste if a.is_global and not a.is_multicast})
    adaylar = [a for d, a, _ in liste if d == dev and any(a in n for n in YEREL)]
    if src:
        adaylar = [a for a in adaylar if str(a) == src] or adaylar
    if adaylar:
        bos["adres"] = str(adaylar[0])
        bos["dolu53"] = dolu(dinleyen, bos["adres"])
    hedef = bagli or bos["adres"]
    bayrak = [dyn for _, a, dyn in liste if str(a) == hedef]
    if bayrak:
        bos["dhcp"] = "dhcp" if bayrak[0] else "sabit"
    return bos


if __name__ == "__main__":
    # ek_yol yalnız birim testleri içindir (playbook vermez)
    istek = json.loads(sys.argv[1]) if len(sys.argv) > 1 else {}
    print(json.dumps(oku(istek.get("bagli", ""), istek.get("ek_yol", SBIN))))
