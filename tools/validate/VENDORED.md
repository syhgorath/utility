# Vendored: sshpocket paket doğrulayıcısı

Bu klasördeki dosyalar sshpocket'ten KOPYALANMIŞTIR; elle düzenlemeyin. Güncellemek için: `tools/sync-validator.sh <sshpocket-dizini>`.

- kaynak: https://github.com/syhgorath/sshpocket (commit `957bd65`, sürüm `3.6.21`)
- tarih: 2026-11-04

| dosya | sha256 |
|---|---|
| `component_validate.py` | `44bc81fb466b6810dacdb9c1f22dc1cad87dcbf9b853200bdf8c7bb535031589` |
| `component_manifest.py` | `a0a07cc0c7ef81eb739c1c0bdc85184a2ca4117fd9f92d9a5341facd2d807c26` |

> **Not (2026-12-21):** bu Python kopyası eski kabuk motorundan kalmadır ve yeni denetimleri içermez (ör. kart özeti/okuma eylemi sudo uyarısı). Güncel doğrulayıcı Go'dadır; CI'daki `keylab-dogrulayici` işi KeyLab'ı sabit bir commit'ten derleyip paketi onunla da denetler. Kopya şimdilik yalnız `--strict` geçmişiyle uyum için durur.
