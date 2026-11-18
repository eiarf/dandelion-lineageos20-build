# Catatan Konteks Proyek & Handoff untuk Antigravity

Dokumen ini berisi ringkasan lengkap tujuan, keputusan teknis, batasan perangkat, dan status terkini dari folder `dandelion_buildrom` agar AI agent / Antigravity di laptop dapat langsung melanjutkan pekerjaan tanpa mengulang diskusi dari awal.

---

## 1. Profil Perangkat & Tujuan Utama User

- **Perangkat:** Xiaomi **Redmi 9A** (codename perangkat: `dandelion`, menggunakan unified device tree **`blossom`** — MediaTek Helio G25 / MT6762G, 8× Cortex-A53, GPU PowerVR GE8320, eMMC 5.1, RAM 2 GB / 3 GB).
- **Tujuan ROM:** Membuat custom ROM **sangat ringan, smooth, hemat RAM tanpa LMK brutal, dan baterai awet (setara Android 11)** untuk 3 skenario utama user:
  1. **Sleepcall Discord berjam-jam:** Aplikasi Discord tidak boleh mati di background (oleh LMK maupun Doze/Battery Optimization).
  2. **Google Maps + Bluetooth TWS + NewTube (`aleixrodriala/newtube`) di jalan:** Tetap lancar dan tidak patah-patah saat dipakai bersamaan.
  3. **Baterai awet:** Minim proses background/wakelock yang tidak perlu.

---

## 2. Keputusan Teknis yang Sudah Disepakati

| Topik | Keputusan | Alasan |
|---|---|---|
| **Base ROM** | **LineageOS 20 (`lineage-20.0`, Android 13)** | Paling ringan untuk RAM 2–3 GB dibanding LineageOS 21 (Android 14). |
| **Mengapa bukan Nusantara-ROM 13** | **Ditolak** | Repo inti `Nusantara-ROM` branch `13` (`android_vendor_nusantara`, `android_frameworks_base`, `SystemUI`, `Launcher3`) berstatus 404/private secara publik, memakai SSH remote private, dan kustomisasi UI Nusantara jauh lebih berat di SystemUI/RAM dibanding LineageOS 20. |
| **GApps** | **Tetap pakai GApps minimal (`MindTheGapps-13.0.0-arm64`)** | User membutuhkan **Google Maps**. `MindTheGapps` adalah paket minimal resmi LineageOS 20 (Play Services + Play Store inti tanpa bloatware). `BoardConfig.mk` tree `blossom` sudah menyisakan ruang partisi untuk GApps (~1 GB `/system` + ~200 MB `/product`). |
| **Kernel & Governor** | **Prebuilt kernel `blossom` + tuning `schedutil` di `init.blossom.power.rc`** | Tree `blossom` memakai `TARGET_FORCE_PREBUILT_KERNEL := true`. Source kernel alternatif (`niigo_kernel_xiaomi_blossom` Linux 4.19) hanya punya `schedutil`, `powersave`, `conservative` (tidak punya `blu_schedutil`). Porting `blu_schedutil` ke kernel MT6765 dengan EAS/PPM/DVFSRC berisiko tidak sinkron; tuning `schedutil` + zRAM + I/O lebih aman dan berdampak nyata. |
| **Android Go (`low_ram`)** | **JANGAN diaktifkan (`ro.config.low_ram=true` dilarang)** | Mode Go mematikan **Picture-in-Picture (PiP)** dan fitur multitasking yang dibutuhkan untuk Maps + NewTube. |

---

## 3. Rincian Tweak yang Sudah Ditanam (`tweaks/apply_dandelion_tweaks.sh`)

Script `build_rom.sh` otomatis menjalankan `tweaks/apply_dandelion_tweaks.sh` (secara *idempotent* dengan `git checkout -- .` pada `device/xiaomi/blossom` terlebih dahulu, bisa dilewati dengan `--no-tweaks`):

1. **`lineage_blossom.mk`:** Mematikan UI Blur (`TARGET_SUPPORTS_BLUR := false`, `TARGET_ENABLE_BLUR := false`) untuk meringankan GPU PowerVR GE8320 & RAM.
2. **`rootdir/etc/fstab.mt6762` & `fstab.mt6765`:** Mengubah `zramsize=50%,zram_backingdev_size=512M,max_comp_streams=8` -> `zramsize=75%,max_comp_streams=8` agar ruang zRAM lebih besar tanpa *writeback* ke eMMC 5.1 yang lambat dan menyebabkan *stutter*.
3. **`vendor.prop`:**
   - Mengubah `ro.lmk.kill_heaviest_task=true` -> `false` agar LMK tidak menargetkan proses besar seperti Discord saat sleepcall.
   - Menambahkan `persist.device_config.activity_manager_native_boot.use_freezer=true` (Cached App Freezer) agar app background dibekukan (0% CPU) sambil tetap dipertahankan di memori.
   - Menambahkan `bluetooth.hci.erroneous_data_reporting.enabled=false` untuk stabilitas audio Bluetooth TWS/voice call.
4. **`rootdir/etc/init.blossom.power.rc`:**
   - Menaikkan `vm/swappiness` dari `60` -> `100` (agar memori tidak aktif dikompres ke zRAM daripada langsung di-kill LMK).
5. **`BoardConfig.mk`:**
   - Menambahkan `BOARD_PRODUCTIMAGE_PARTITION_RESERVED_SIZE := 367001600` (~350 MB) dan `BOARD_PRODUCTIMAGE_EXTFS_INODE_COUNT := 8192` agar partisi `/product` punya sisa ruang dan inode melimpah untuk instalasi GApps pihak ketiga seperti NikGapps tanpa harus mengubah target partisi.
   - Menurunkan `vm/vfs_cache_pressure` dari `130` -> `100`.
   - Menyetel `schedutil`: `up_rate_limit_us` `500` -> `1000`, `down_rate_limit_us` `20000` -> `25000`.
   - Mematikan `systracker` (`tracker_run 0`) dan membatasi `perf_cpu_time_max_percent 10` saat boot selesai.
5. **`remove_packages/Android.mk`:** Menambahkan debloat aman (`BasicDreams`, `LiveWallpapersPicker`, `PhotoTable`) tanpa menghapus browser/aplikasi esensial atau merusak PiP.
6. **`rro_overlays/FrameworksResOverlayBlossom/res/values/config.xml`:** Mematikan `config_pinnerHomeApp` (`false`) agar launcher tidak mengunci RAM, dan mematikan `config_zramWriteback` (`false`) agar selaras dengan fstab tanpa backingdev eMMC.

---

## 4. Struktur File di Folder Ini

- `build_rom.sh` — Script build utama untuk LineageOS 20 (`lineage-20.0`), mendukung flag `--workdir`, `--jobs`, `--sync-jobs`, `--no-tweaks`, `--skip-deps`, `--skip-sync`, `--clean`.
- `local_manifests/lineage-20.xml` — Local manifest tervalidasi (6 project dari `AsTechpro20`, `LineageOS`, `TelegramAt25`, `25ji-Telegram-de`: device tree, `sepolicy_vndr`, `hardware/mediatek`, prebuilt kernel + symlink `kernel/xiaomi/blossom`, vendor blobs, dan `RevampedFMRadio` yang dipanggil `device.mk`).
- `tweaks/apply_dandelion_tweaks.sh` — Tweak ringan otomatis sebelum `source build/envsetup.sh`.
- `SERVER_BUILD_GUIDE.md` — Panduan setup Linux, swap, `tmux`, sideload ROM + MindTheGapps 13.0, serta checklist optimasi pasca-flash (Discord Unrestricted, NewTube paksa codec AVC/H.264 <=480p, Offline Maps, Play Store auto-update off).
- `BUILD_ROM.md` — Catatan teknis arsitektur `blossom` / `dandelion`.
- `README.md` — Ringkasan & quick start.

---

## 5. Status Saat Ini & Tugas Antigravity di Laptop

### Status Terkini
- Seluruh script dan `local_manifests/lineage-20.xml` sudah valid secara struktur (LF line endings, valid XML, seluruh repo & branch GitHub sudah dicek eksistensinya).
- **Belum pernah dijalankan / di-compile secara aktual** (`repo sync` dan `mka bacon` belum dieksekusi karena sebelumnya dikerjakan di PC Windows tanpa WSL/Linux).

### Yang Perlu Dilakukan Antigravity di Laptop
1. **Cek Lingkungan Build di Laptop User:**
   - Build Android ROM **wajib berjalan di Linux `x86_64`** (Ubuntu 22.04 LTS native/dual-boot, **WSL2 Ubuntu 22.04**, atau **VPS/server Linux via SSH**).
   - **Syarat resource wajib dicek sebelum mulai:**
     - Free disk **minimal 300–350 GB** (jika memakai **WSL2**, `WORK_DIR` **WAJIB** di filesystem Linux `/home/<user>/android/lineage-20`, **jangan** di `/mnt/c` atau `/mnt/d` karena NTFS/case-sensitivity akan mematahkan atau memperlambat build drastis).
     - RAM + Swap **minimal 16–32 GB** (jika di WSL2, pastikan `.wslconfig` mengalokasikan RAM & `swap=32GB`; jika di laptop RAM 8 GB, sarankan pakai VPS/server Linux daripada memaksakan build lokal).
2. **Validasi Script di Linux:**
   - Jalankan `bash -n build_rom.sh tweaks/apply_dandelion_tweaks.sh` untuk verifikasi syntax sebelum eksekusi.
3. **Eksekusi & Monitoring Build:**
   - Jalankan `./build_rom.sh` (gunakan `--jobs N` menyesuaikan RAM/suhu laptop, misal `--jobs 4` atau `--jobs 6` di dalam `tmux`).
   - Catatan penting upstream `device_xiaomi_blossom`: `vendorsetup.sh` otomatis memanggil `applyPatches.sh` saat `source build/envsetup.sh` (men-apply patch di `patches/bionic`, `patches/frameworks`, `patches/packages`). Jika terjadi konflik patch atau error compile (`mka bacon`), bantu analisis dan perbaiki log error-nya.
4. **Pasca-Build (Flashing & Setup):**
   - Pastikan output `lineage-20.0-*-UNOFFICIAL-blossom.zip` dan `recovery.img` terbentuk di `out/target/product/blossom/`.
   - Pandu user flash sesuai `SERVER_BUILD_GUIDE.md`: flash `recovery.img` -> format data -> sideload ROM -> reboot recovery -> sideload `MindTheGapps-13.0.0-arm64-*.zip` -> reboot -> terapkan checklist optimasi Discord/NewTube/Maps/Play Store.
