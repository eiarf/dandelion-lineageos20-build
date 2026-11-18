# Build LineageOS 20 (Android 13) for Xiaomi Redmi 9A (`dandelion` / `blossom`)

Paket `local_manifests`, script build otomatis, dan tweak ringan untuk build **LineageOS 20 (Android 13)** bagi **Xiaomi Redmi 9A (`dandelion`)** menggunakan unified tree **`blossom`** (MediaTek MT6762G / MT6765) di server Linux.

## Struktur Folder

- [`build_rom.sh`](build_rom.sh) — Script otomatis: cek environment, install dependency Ubuntu/Debian, `repo init`, pasang `local_manifests`, `repo sync`, terapkan tweak ringan, lalu compile (`mka bacon`).
- [`local_manifests/lineage-20.xml`](local_manifests/lineage-20.xml) — Manifest tree `blossom` siap build untuk LineageOS 20 (Android 13).
- [`tweaks/apply_dandelion_tweaks.sh`](tweaks/apply_dandelion_tweaks.sh) — Tweak otomatis untuk `dandelion` (matikan blur UI, naikkan zRAM ke 75% tanpa writeback eMMC lambat, `swappiness=100`, aktifkan Cached App Freezer, ubah `ro.lmk.kill_heaviest_task=false` agar Discord sleepcall lebih aman, tuning `schedutil`, dan debloat ringan).
- [`SERVER_BUILD_GUIDE.md`](SERVER_BUILD_GUIDE.md) — Panduan lengkap setup server Linux, swap, jalankan build via `tmux`, flash ROM + **MindTheGapps 13.0**, dan optimasi aplikasi.
- [`BUILD_ROM.md`](BUILD_ROM.md) — Catatan teknis struktur tree `blossom` / `dandelion` dan daftar tweak.

## Quick Start (di Server Linux Ubuntu 22.04 LTS `x86_64`)

```bash
# 1. Upload seluruh folder dandelion_buildrom ke server, lalu masuk ke foldernya
cd ~/dandelion_buildrom
chmod +x build_rom.sh tweaks/apply_dandelion_tweaks.sh

# 2. Jalankan di dalam tmux agar build tidak putus jika SSH terputus
tmux new -s rombuild

# Build LineageOS 20 (Android 13, dengan tweak ringan otomatis):
./build_rom.sh

# Atau build tanpa tweak (stock device tree):
./build_rom.sh --no-tweaks
```

Hasil ROM akan keluar di `~/android/lineage-20/out/target/product/blossom/lineage-20.0-*.zip`.
