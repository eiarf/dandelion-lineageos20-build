# Catatan Teknis Tree `blossom` / `dandelion` (LineageOS 20)

Dokumen ini merangkum arsitektur manifest dan daftar tweak pada [`local_manifests/lineage-20.xml`](local_manifests/lineage-20.xml) dan [`tweaks/apply_dandelion_tweaks.sh`](tweaks/apply_dandelion_tweaks.sh).

## 1. Kenapa Codename-nya `blossom`?

Xiaomi merilis beberapa perangkat entry-level berchipset **MediaTek Helio G25 / G35 (MT6762G / MT6765)** dengan hardware yang hampir identik. Di komunitas custom ROM, semuanya digabung dalam satu **unified device tree** bernama **`blossom`**:

- **`dandelion`**: Redmi 9A, Redmi 9I, Redmi 9I Sport, Redmi 10A
- **`angelica` / `angelican`**: Redmi 9C / 9C NFC
- **`cattail`**: Redmi 9 Active / 9 India / 9AT
- **`angelicain`**: Poco C3 / C31

Karena memakai unified tree, target `lunch` / `breakfast` yang dipakai saat build adalah **`blossom`** (`lineage_blossom-userdebug`), bukan `dandelion`, dan hasilnya otomatis mendeteksi varian `dandelion` saat boot melalui `libinit_xiaomi_blossom`.

## 2. Pemetaan Direktori di Source LineageOS 20

Di dalam root source (`~/android/lineage-20`), semua komponen ditaruh oleh `repo sync` melalui `.repo/local_manifests/blossom.xml` ke path berikut:

| Komponen | Path di Source Tree | Keterangan |
|---|---|---|
| Device Tree | `device/xiaomi/blossom` | Konfigurasi `BoardConfig.mk`, `device.mk`, `lineage_blossom.mk`, overlay, sepolicy device |
| Prebuilt Kernel & Headers | `device/xiaomi/blossom-kernel` (+ symlink ke `kernel/xiaomi/blossom`) | Menggunakan prebuilt `kernel`, `dtb.img`, `dtbo.img`, dan `headers/` (`TARGET_FORCE_PREBUILT_KERNEL := true`) |
| Vendor Blobs | `vendor/xiaomi/blossom` | Proprietary libraries & firmware (`BoardConfigVendor.mk`, `blossom-vendor.mk`) |
| MediaTek SEPolicy | `device/mediatek/sepolicy_vndr` | Kebijakan SELinux khusus chipset MediaTek |
| MediaTek Hardware | `hardware/mediatek` | HAL & library hardware MediaTek |
| FM Radio | `packages/apps/RevampedFMRadio` | Dibutuhkan karena dipanggil oleh `PRODUCT_PACKAGES` di `device.mk` |

## 3. Rincian Tweak Otomatis (`tweaks/apply_dandelion_tweaks.sh`)

Saat `build_rom.sh` dijalankan tanpa `--no-tweaks`, script akan memodifikasi `device/xiaomi/blossom` secara *idempotent* sebelum compile:

1. **Matikan UI Blur (`lineage_blossom.mk`):** Mengubah `TARGET_SUPPORTS_BLUR` dan `TARGET_ENABLE_BLUR` ke `false` untuk mengurangi beban GPU PowerVR GE8320 & RAM.
2. **Optimasi zRAM (`fstab.mt6762` & `fstab.mt6765`):** Menaikkan `zramsize` dari `50%` menjadi `75%` (`lz4`) dan menghapus `zram_backingdev_size=512M` agar tidak melakukan writeback ke eMMC yang lambat.
3. **LMK & App Freezer (`vendor.prop`):** Mengubah `ro.lmk.kill_heaviest_task=false` agar Discord/call tidak mudah jadi target utama LMK, serta mengaktifkan `persist.device_config.activity_manager_native_boot.use_freezer=true` agar app background dibekukan (0% CPU).
4. **Tuning VM & Scheduler (`init.blossom.power.rc`):** Menaikkan `vm/swappiness` ke `100`, menurunkan `vfs_cache_pressure` ke `100`, dan mengatur `schedutil` (`up_rate_limit_us=1000`, `down_rate_limit_us=25000`).
5. **Debloat Ringan (`remove_packages/Android.mk`):** Menghapus `BasicDreams`, `LiveWallpapersPicker`, dan `PhotoTable` tanpa mengaktifkan `ro.config.low_ram=true` (sehingga Picture-in-Picture & split-screen untuk Maps + NewTube tetap berfungsi).

## 4. Memakai Repo Fork Pribadi

Jika kamu ingin mengganti salah satu repo (misalnya memakai fork device/vendor milikmu sendiri di GitHub):

1. Buka [`local_manifests/lineage-20.xml`](local_manifests/lineage-20.xml).
2. Tambahkan `<remote>` baru atau ubah atribut `name`, `remote`, dan `revision` pada `<project>` terkait.
3. Jalankan ulang `./build_rom.sh` (atau `./build_rom.sh --no-tweaks` jika sudah menerapkan tweak di repo fork-mu sendiri).
