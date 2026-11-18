# AGENTS.md — Handoff & Petunjuk Agen untuk Build Lokal di PC

Dokumen ini adalah instruksi operasional untuk AI Agent (Antigravity atau coding agent lainnya) yang berjalan di PC lokal user untuk mengeksekusi dan mengawal kompilasi custom ROM **LineageOS 20 (Android 13)** untuk **Xiaomi Redmi 9A (`dandelion` / `blossom`)**.

---

## 1. Identitas Perangkat & Prioritas User

- **Device:** Xiaomi Redmi 9A (codename: `dandelion`, unified tree: `blossom`).
- **Chipset:** MediaTek Helio G25 / MT6762G (8x Cortex-A53, GPU PowerVR GE8320, eMMC 5.1).
- **RAM:** Varian 2 GB / 3 GB.
- **Base ROM:** **LineageOS 20 (`lineage-20.0`, Android 13)** + **MindTheGapps 13.0 (arm64)**.
- **PENTING:** Android Go mode dilarang (`ro.config.low_ram=true` dilarang) agar Picture-in-Picture (PiP) dan multi-window tidak mati.

### 3 Skenario Utama Pemakaian:
1. **Sleepcall Discord Berjam-jam:** Discord di background tidak boleh mati oleh LMK maupun battery saver.
2. **Google Maps + Bluetooth TWS + NewTube:** Multitasking lancar tanpa audio patah-patah atau app reload agresif.
3. **Baterai Awet:** Minim wakeups dan overhead CPU background.

---

## 2. Aturan Kritis Lingkungan Build di PC (Windows + WSL2)

Build Android ROM **WAJIB** dijalankan di dalam Linux x86_64 (**WSL2 Ubuntu 22.04 LTS** direkomendasikan).

> [!CAUTION]
> **JANGAN PERNAH** menjalankan `repo init`, `repo sync`, atau `mka bacon` langsung di mount path Windows (`/mnt/c/...` atau `/mnt/d/...`).
> Filesystem NTFS tidak mendukung case-sensitivity native Linux dan memiliki overhead I/O 99% lebih lambat, yang akan menggagalkan build AOSP.
> Direktori build **WAJIB** berada di dalam filesystem native ext4 WSL2, contoh: `/home/<user>/android/lineage-20`.

### Kebutuhan Resource & Konfigurasi WSL2:
- **Free Storage:** Minimal **300–350 GB**.
  - Jika drive `C:` sempit, distro WSL2 harus dipindah/diinstall di drive `D:` (menggunakan `wsl --export` dan `wsl --import D:\WSL\Ubuntu ...`).
- **RAM & Swap (`.wslconfig` di Windows `%USERPROFILE%\.wslconfig`):**
  Untuk mencegah Java/Soong Out of Memory (OOM) saat compile:
  ```ini
  [wsl2]
  memory=12GB
  processors=8
  swap=32GB
  swapfile=D:\\wsl-swap.vhdx
  ```

---

## 3. Struktur File Proyek

```text
dandelion_buildrom/
├── AGENTS.md                          # Dokumen ini (instruksi kerja agent)
├── catatan.md                         # Catatan teknis handoff proyek
├── build_rom.sh                       # Script automasi build utama
├── local_manifests/
│   └── lineage-20.xml                 # Local manifest tervalidasi
├── tweaks/
│   └── apply_dandelion_tweaks.sh      # Tweak performa/RAM/Discord/baterai
├── BUILD_ROM.md                       # Catatan arsitektur blossom
├── SERVER_BUILD_GUIDE.md              # Panduan setup manual, flash & optimasi
└── README.md                          # Quick start
```

---

## 4. Daftar Repository GitHub Terkait

Semua repo dan branch berikut sudah diverifikasi kompatibilitasnya per November 2026:

| Komponen | Repository GitHub | Branch | Peran |
|---|---|---|---|
| **Base ROM** | [LineageOS/android](https://github.com/LineageOS/android) | `lineage-20.0` | Source inti LineageOS 20 (ASB Security Patch aktif) |
| **Device Tree** | [AsTechpro20/android_device_xiaomi_blossom](https://github.com/AsTechpro20/android_device_xiaomi_blossom) | `lineage-20` | Konfigurasi device `blossom` (patches, sepolicy, init, overlays) |
| **Kernel (Prebuilt)** | [TelegramAt25/device_xiaomi_blossom-kernel](https://github.com/TelegramAt25/device_xiaomi_blossom-kernel) | `lineage-20` | Kernel prebuilt stabil + header + dtb/dtbo |
| **Vendor Blobs** | [TelegramAt25/proprietary_vendor_xiaomi_blossom](https://github.com/TelegramAt25/proprietary_vendor_xiaomi_blossom) | `lineage-20` | Binary blobs kamera, radio, audio, sensor, IMS/VoLTE |
| **MediaTek Hardware** | [TelegramAt25/android_hardware_mediatek](https://github.com/TelegramAt25/android_hardware_mediatek) | `lineage-20_blossom` | HAL MediaTek Android 13 |
| **SEPolicy MediaTek** | [LineageOS/android_device_mediatek_sepolicy_vndr](https://github.com/LineageOS/android_device_mediatek_sepolicy_vndr) | `lineage-20` | Kebijakan SELinux resmi vendor MediaTek |
| **FM Radio App** | [25ji-Telegram-de/android_packages_apps_RevampedFMRadio](https://github.com/25ji-Telegram-de/android_packages_apps_RevampedFMRadio) | `tomfoolery` | Aplikasi FM Radio yang dipanggil oleh `device.mk` |
| **Kernel Source (Alternatif)** | [TelegramAt25/niigo_kernel_xiaomi_blossom](https://github.com/TelegramAt25/niigo_kernel_xiaomi_blossom) | `yoka_rb2` / `blooming` | Source kernel Linux 4.19.275 (opsi upgrade di masa depan) |
| **GApps Minimal** | [MindTheGapps](https://androidfilehost.com/?w=files&flid=322872) | `13.0.0-arm64` | GApps minimal resmi LineageOS untuk Google Maps |
| **NewTube (App)** | [aleixrodriala/newtube](https://github.com/aleixrodriala/newtube) | `master` | Pemutar YouTube ringan tanpa Google Services |

---

## 5. Ringkasan Tweak Ditanam (`apply_dandelion_tweaks.sh`)

Script `build_rom.sh` otomatis memanggil `tweaks/apply_dandelion_tweaks.sh` sebelum compile:
1. **Matikan UI Blur (`lineage_blossom.mk`):** Mengurangi beban GPU PowerVR dan RAM.
2. **zRAM 75% tanpa Writeback eMMC (`fstab.mt6762` & `fstab.mt6765`):** Mencegah stutter akibat eMMC 5.1 lambat.
3. **LMK & App Freezer (`vendor.prop`):** `ro.lmk.kill_heaviest_task=false` (lindungi Discord) dan `use_freezer=true` (bekukan background 0% CPU).
4. **Bluetooth HCI Stability (`vendor.prop`):** `bluetooth.hci.erroneous_data_reporting.enabled=false`.
5. **VM & Schedutil (`init.blossom.power.rc`):** `swappiness=100`, `vfs_cache_pressure=100`, `up_rate_limit_us=1000`, `down_rate_limit_us=25000`.
6. **Matikan Systracker & CPU Profiling Overhead:** `tracker_run 0` dan `perf_cpu_time_max_percent 10`.
7. **Unpin Launcher & Sync zRAM Writeback (`FrameworksResOverlayBlossom`):** `config_pinnerHomeApp=false` dan `config_zramWriteback=false`.
8. **Debloat Ringan (`remove_packages/Android.mk`):** Hapus screensaver/live wallpaper tanpa mematikan PiP.

---

## 6. Prosedur Eksekusi Build

### Langkah 1: Masuk ke WSL2 dan Salin Proyek ke Filesystem Linux
```bash
# Buat folder kerja di ext4 home
mkdir -p ~/android/lineage-20
mkdir -p ~/dandelion_buildrom

# Salin script dan manifest dari mount Windows
cp -r /mnt/d/dandelion_buildrom/* ~/dandelion_buildrom/
cd ~/dandelion_buildrom

# Pastikan izin eksekusi dan line ending LF
sed -i 's/\r$//' build_rom.sh tweaks/*.sh local_manifests/*.xml
chmod +x build_rom.sh tweaks/*.sh
```

### Langkah 2: Validasi Syntax Script
```bash
bash -n build_rom.sh tweaks/apply_dandelion_tweaks.sh
```

### Langkah 3: Jalankan Build di Dalam `tmux`
```bash
sudo apt-get update && sudo apt-get install -y tmux
tmux new -s rombuild
cd ~/dandelion_buildrom

# Jalankan build lengkap (sync + tweaks + compile)
# Rekomendasi: batasi --jobs sesuai CPU/RAM laptop/PC, misal --jobs 6
./build_rom.sh --jobs 6
```

### Opsi Perintah Tambahan:
- Rebuild tanpa sync ulang (setelah source sudah ada):
  ```bash
  ./build_rom.sh --skip-deps --skip-sync --jobs 6
  ```
- Rebuild bersih:
  ```bash
  ./build_rom.sh --skip-deps --skip-sync --clean --jobs 6
  ```
- Build tanpa tweak kustom (stock tree):
  ```bash
  ./build_rom.sh --no-tweaks --jobs 6
  ```

---

## 7. Penanganan Masalah Umum saat Build

1. **Error `Killed` atau `OutOfMemoryError` saat compile Java/Soong:**
   - Tambah swapfile di Linux: `sudo fallocate -l 32G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile`.
   - Turunkan thread kompilasi: jalankan dengan `--jobs 4`.
2. **Patch Konflik saat `breakfast blossom`:**
   - File `device/xiaomi/blossom/vendorsetup.sh` otomatis mengeksekusi `applyPatches.sh`.
   - Jika ada patch dari `patches/` yang gagal karena perbedaan branch LineageOS 20 (misalnya patch Blissify), buka `applyPatches.sh`, nonaktifkan baris patch yang bermasalah, lalu jalankan ulang breakfast.
3. **Repo Sync Timeout / Error 429:**
   - Jalankan ulang dengan `--sync-jobs 4` untuk membatasi koneksi paralel.

---

## 8. Verifikasi Output & Langkah Flash

Hasil build berada di:
`~/android/lineage-20/out/target/product/blossom/`
- `lineage-20.0-*-UNOFFICIAL-blossom.zip`
- `recovery.img`
- `boot.img`

### Urutan Flash ke Perangkat:
1. `fastboot flash recovery recovery.img` -> masuk recovery.
2. Format Data / Factory Reset.
3. `adb sideload lineage-20.0-*-UNOFFICIAL-blossom.zip`.
4. Reboot to Recovery -> `adb sideload MindTheGapps-13.0.0-arm64-*.zip`.
5. Reboot System.
6. Terapkan konfigurasi pasca-flash: Discord *Battery Unrestricted*, NewTube *H.264 ≤480p*, Google Maps *Offline Areas*.
