# CHECKPOINT — dandelion / blossom (DumbOS Android 13 / lineage-20.0 `-user` SELinux Enforcing)

- **Tanggal/Waktu:** 2026-12-04 21:05 WIB (Fase 1 — Audit Pre-Flight Selesai, Manifest & Script Diperbaiki & Siap Push ke Branch `dumbos`)
- **Status Fase:** Fase 1 (Persiapan, Audit Menyeluruh & Validasi Pre-Flight) — *Belum sync/build sesuai instruksi user*
- **GitHub Target:** `https://github.com/eiarf/dandelion-lineageos20-build` branch **`dumbos`**
- **Build Server:** `waffle.serverhive.in` (`192` vCPU, `755 GiB` RAM, `5.7 TiB` free di `/serverhive5`; working tree target: `/serverhive5/eiarf/dumbos-13`, mematuhi batas plan 2 source bersama `/serverhive5/eiarf/rising17`)
- **Platform Base:** `DumbOS-ROM/android` branch `lineage-20.0` (`-m default.xml`, BUKAN `lineage-ul.xml`)
  - `vendor/dumbos` (`DumbOS-ROM/android_vendor_dumbos@lineage-20.0`, commit `45b2f059`, `eeefe060`, `6009886d`)
  - `vendor/partner_gms` (`DumbOS-ROM/android_vendor_partner_gms@master`, commit `d0cd7cbc` zip2zip fix — `microG` + `AuroraStore`, tanpa MindTheGapps/NikGapps)
  - `packages/apps/Settings` (`DumbOS-ROM/android_packages_apps_Settings@lineage-20.0`)
  - `frameworks/base` (`DumbOS-ROM/android_frameworks_base@lineage-20.0`)
- **Build Variant & SELinux:** **`lineage_blossom-user`** (`ro.build.type=user`, **SELinux Enforcing**, `SELINUX_IGNORE_NEVERALLOWS` dihapus & semua neverallow dibersihkan via `mka selinux_policy`)
- **Kernel Source:** `jonjeexe/niigo_kernel_xiaomi_blossom` branch `niigo_yoka` (Linux `4.19.325`, R-vendor 4.19 eBPF, built-in `WMT`/`WLAN`/`BT`/`GPS`/`FM`/`FPSGO`/`MT6357_ACCDET`, `CONFIG_MTK_PTPOD=y` / `eem_v2`, `CONFIG_PSTORE_RAM=y`, + patch `CONFIG_CRYPTO_LZ4=y`)
- **Build ID / Artifact Terakhir:** *(Belum di-build)*
- **Batas Partisi Fisik (`device/xiaomi/blossom/BoardConfig.mk`):**
  - `boot` <= `67,108,864` bytes (64.0 MiB)
  - `recovery` <= `67,108,864` bytes (64.0 MiB)
  - `dtbo` <= `8,388,608` bytes (8.0 MiB)
  - `cache` <= `452,984,832` bytes (~432.0 MiB)
  - `super` (`BOARD_MAIN_SIZE`, gabungan `system + vendor + product + odm + system_ext`) <= `4,829,741,056` bytes (~4.50 GiB; fisik `4,831,838,208` bytes)
- **Target Download Lokal:** `D:\Custom Rom's Stuff\Project Custom Rom Xiaomi 9A\build by me`

---

## 1. Do Not Break List (Target Verifikasi Bring-Up & Rilis)

- [ ] **Build Variant & SELinux:** `ro.build.type=user`, `getenforce == Enforcing`, `mka selinux_policy` lulus `0` neverallow error
- [ ] **Boot & Mata Debugging:** Tembus bootanimation -> ADB stabil (via Developer Options), `pstore`/`ramoops` (`ramoops@b0000000`, `no-map`) aktif dan terbaca di `/sys/fs/pstore`
- [ ] **Display & Touch (`720x1600 @ 60Hz`, PowerVR GE8320, HWC 2.1):** Fluid tanpa lag bootanimation (`REThreaded` patch aktif), brightness curve normal (`low_gamma`), UI blur OFF
- [ ] **Audio Speaker, 3.5mm Jack & Bluetooth TWS:** Speaker + `mt6357-accdet` (built-in `=y`) deteksi jack 3.5mm bekerja; Bluetooth A2DP/HFP stabil (`bluetooth.hci.erroneous_data_reporting.enabled=false`) untuk musik di jalan & Discord voice
- [ ] **GNSS/GPS, Wi-Fi, RIL/VoLTE & Sensor:** `mnld` / GPS lock akurat & stabil untuk Google Maps; Wi-Fi tanpa spam error `LinkLayerStats`; RIL/IMS/VoLTE & sensor berjalan dengan `0` daemon restart loop
- [ ] **DumbOS UX & Branding:** `DumbLauncher`, Monochrome Engine, OnePlus Slate Fonts (`13` file `*Slate*` + `fonts.xml`), SetupWizard `DISABLED`, `microG` (`GmsCore`/`FakeStore`/`GsfProxy`, auto-whitelisted & auto-granted lokasi oleh `dumbos-setup`) + `AuroraStore` berfungsi untuk Google Maps & Discord
- [ ] **Underclock (Opsi A), Safe EEM Undervolt & Custom EAS Governor:**
  - Cluster L (`policy0`, PPM cluster `0`, Big 4× A53): max **`1617 MHz`** (OPP 9, stok `768.75 mV` -> `~743.75 mV` dgn UV)
  - Cluster LL (`policy4`, PPM cluster `1`, Little 4× A53): max **`1050 MHz`** (OPP 8, stok `800.00 mV` -> `~775.00 mV` dgn UV)
  - `powerhint.json` dijinakkan (`LAUNCH` 1200ms @ 1484/948 MHz, `INTERACTION` 400ms @ 1085/846 MHz)
  - Undervolt EEM aman (`-4` step = `-25.0 mV`, applied pasca `sys.boot_completed=1`, hardware-clamped >= `600 mV` `VMIN`, `VSRAM` tracking otomatis, guard kernel `[-6..+6]`, SELinux `proc_eem` Enforcing-clean)
  - Governor EAS-native `schedutil` ditingkatkan (`iowait_boost_enable=0` default, per-cluster `up/down_rate_limit_us`, margin utilisasi hemat daya; `conservative`/`powersave` tetap tersedia)
- [ ] **Discord Sleepcall & RAM Management (2–3 GB RAM):**
  - `zRAM 75%` **`lz4`** (`CONFIG_CRYPTO_LZ4=y` terverifikasi) tanpa writeback eMMC lambat + `swappiness=100` + `vfs_cache_pressure=100`
  - `ro.lmk.kill_heaviest_task=false`, `ro.lmk.swap_free_low_percentage=10`, `ro.lmk.upgrade_pressure=100`
  - Cached App Freezer aktif (`use_freezer=true`), `max_cached_processes=8` (dari `dumbos-setup` untuk 2 GB RAM)
  - `ro.config.low_ram` TIDAK diaktifkan

---

## 2. Temuan Audit Pre-Flight (Ditangkap Sebelum Build!)

Seluruh manifest, device tree, sepolicy, kernel source, dan toolchain server sudah diaudit secara menyeluruh pada `2026-12-04 20:55–21:05 WIB`:

1. **[BLOCKER `-user` DITANGKAP] `SELINUX_IGNORE_NEVERALLOWS := true` dilarang pada Android 13 `-user`:** `system/sepolicy/Android.mk:83–85` membatalkan build secara keras (`$(error SELINUX_IGNORE_NEVERALLOWS := true cannot be used in user builds)`), sementara `device/xiaomi/blossom/BoardConfig.mk:311` menyetelnya. **Solusi:** hapus flag tersebut dan bersihkan seluruh pelanggaran neverallow di `device/xiaomi/blossom/sepolicy/vendor/` (`hal_fingerprint_default.te` conflict marker, `init.te` `vendor_file execute_no_trans`, `vendor_init.te` generic `proc:file`, `hal_power_default.te` generic `proc:file` + `dac_override`, `mtk_hal_audio.te` `execmem`, `system_app.te` `proc_pagetypeinfo`/`proc_vmallocinfo` `rw`), lalu uji cepat via `scripts/build_user.sh --sepolicy` (`mka selinux_policy`).
2. **[SILENT ENFORCING BUG DITANGKAP] `vendor_init` tidak punya izin Enforcing ke `/proc/eem`, `/proc/ppm`, dan `sysfs_systracker`:** `sepolicy_vndr` belum mendefinisikan `proc_eem` dan tidak mengizinkan `vendor_init` menulis `proc_ppm` / `sysfs_systracker`. Tanpa aturan eksplisit ini, undervolt EEM, PPM underclock, dan disable systracker akan ditolak diam-diam di SELinux Enforcing. **Solusi:** tambahkan `type proc_eem`, `genfscon proc /eem`, dan izin `vendor_init` terisolasi untuk `proc_eem`, `proc_ppm`, `sysfs_systracker`.
3. **[KERNEL BUG DITANGKAP] `CONFIG_CRYPTO_LZ4=y` belum aktif di `jonjeexe` `blossom_defconfig`:** `drivers/block/zram/Kconfig` hanya mengaktifkan `CRYPTO_LZO` secara default; `init.blossom.power.rc` (`write /sys/block/zram0/comp_algorithm lz4`) akan gagal diam-diam tanpa `CONFIG_CRYPTO_LZ4=y`. **Solusi:** aktifkan `CONFIG_CRYPTO_LZ4=y` di patch defconfig + jadikan syarat wajib di `scripts/build_kernel.sh`.
4. **[TOOLCHAIN BUG DITANGKAP] `vdso32/Makefile` memakai `CROSS_COMPILE_COMPAT` & server tidak punya `arm-linux-gnueabi-*`:** Audit server membuktikan `/usr/bin/arm-linux-gnueabi-elfedit` tidak ada, tetapi AOSP tree sudah menyediakan `prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.9/bin` dan `aarch64-linux-android-4.9/bin` + `clang-r450784d`. **Solusi:** `scripts/build_kernel.sh` sudah diperbaiki memakai ketiga prebuilt AOSP tersebut.
5. **[MODUL `.ko` STALE DITANGKAP] `init.mt6762.rc`, `init.mt6765.rc`, `init.project.rc` & `device.mk` masih memanggil `.ko` MIUI lama:** `fpsgo.ko`, `mt6357-accdet.ko`, dan copy `device/xiaomi/blossom-kernel/modules/*` tidak cocok dengan kernel 4.19.325 (semua built-in `=y`, `CONFIG_MODULES` off). **Solusi:** bersihkan di patch device tree `0001`.
6. **[SCRIPT BUG DITANGKAP] Multi-line folded & double-spaced `Subject:` pada patch upstream `blossom`:** `bionic/0001`, `frameworks/av/0001..0002`, `frameworks/native/0001`, `Wifi/0001` punya Subject terlipat/spasi ganda. **Solusi:** `scripts/apply_patches.sh` sudah diupgrade memakai `git mailinfo`.
7. **[CLEAN VERIFIED]:**
   - `local_manifests/blossom_dumbos.xml`: **0** tabrakan path terhadap `default.xml` + `snippets/{lineage,pixel,dumbos}.xml`; **7/7** repo & branch aktif di GitHub.
   - `AndroidProducts.mk`: sudah memiliki `lineage_blossom-user`.
   - `rro_overlays/*Blossom`: **0** konflik terhadap Monochrome / NightMode / DumbLauncher / Recents milik `vendor/dumbos/overlay` (hanya `config_zramWriteback` yang akan diubah ke `false`).
   - `mtk_ppm_platform.h`: terverifikasi `PPM_CLUSTER_L = 0` (Big `policy0`) dan `PPM_CLUSTER_LL = 1` (Little `policy4`).
   - `mt6765.dts` `reserved-memory`: `ramoops@b0000000` (`4 MiB`, `no-map`) aman di dalam RAM 2 GB (`0x40000000..0xC0000000`) tanpa tumpang tindih region fixed.
   - `init.dumbos.rc` (`exec_background u:r:shell:s0`): `domain_trans(init, shell_exec, shell)` di `system/sepolicy/private/init.te:22` bersifat *unconditional* (tetap aktif pada `-user` Enforcing!), dan `dumbos-setup` otomatis men-whitelist & memberi izin lokasi `microG`.

---

## 3. Daftar Patch Aktif (Synced & Idempotent)

### A. Platform Patches (`patches/` — di-apply via `scripts/apply_patches.sh`)
- `patches/frameworks_base/0001-fonts-use-DumbOS-fonts.xml-OnePlus-Slate.patch` — Pasang `fonts.xml` OnePlus Slate DumbOS.
- **Curated Hardware Patches dari `device/xiaomi/blossom/patches/`** (*skip* `Blissify`, `PixelPropsUtils`, dan `0002-DNM-SystemUI-tweak-default-lock-screen-clock-size`):
  - `bionic`: `0001-Let-executables-not-rely-on-sentinels-in-preinit_arr.patch`
  - `frameworks/av`: `0001..0003` (MTK OMX/extractor/libstagefright)
  - `frameworks/base`: `0001-BrightnessUtils-Conditionally-use-low-gamma-implemen.patch`
  - `frameworks/native`: `0001-REThreaded-Use-gen-and-delete-textures-on-all-render.patch`
  - `packages/modules/Wifi`: `0001-wifi-resurrect-mWifiLinkLayerStatsSupported-counter.patch`

### B. Kernel Patches (`patches/kernel_xiaomi_blossom/` — akan di-generate `git format-patch` saat Fase 1 sync)
- `0001-dts-mt6765-add-ramoops-reserved-memory-node.patch` — Tambah node `ramoops@b0000000` (`no-map`, 4 MiB) di `mt6765.dts`.
- `0002-eem-mt6765-clamp-eem_offset-for-safe-undervolt.patch` — Tambah safety clamp `[-6, +6]` (`-37.5 mV .. +37.5 mV`) pada `eem_offset_proc_write()` di `mtk_eem.c`.
- `0003-sched-schedutil-add-iowait_boost_enable-and-eco-margin.patch` — Tingkatkan EAS `schedutil` (`cpufreq_schedutil.c`) dengan sysfs `iowait_boost_enable` (default `0`) dan `util_margin_pct` tunable.
- `0004-defconfig-blossom-dumbos-tuning.patch` — Aktifkan `CONFIG_CRYPTO_LZ4=y`, pastikan `CONFIG_SECURITY_SELINUX=y`, `CONFIG_PSTORE_RAM=y`, `CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y`, nonaktifkan `CONFIG_DEBUG_INFO` untuk produksi `-user`.

### C. Device Tree Patches (`patches/device_xiaomi_blossom/` — akan di-generate `git format-patch` saat Fase 1 sync)
- `0001-blossom-cleanup-user-enforcing-sepolicy-and-builtin-kernel.patch` — Hapus `SELINUX_IGNORE_NEVERALLOWS := true`, perbaiki konflik `hal_fingerprint_default.te`, bersihkan pelanggaran neverallow `-user`, tambah label & izin Enforcing `proc_eem` / `proc_ppm` / `sysfs_systracker` untuk `vendor_init`, nonaktifkan auto-patch mentah `vendorsetup.sh`, hapus copy `.ko` & `insmod`/`modprobe` stale (`fpsgo.ko`, `mt6357-accdet.ko`), dan ganti `BlissSystemUI` -> `SystemUI` di `device.mk`.
- `0002-blossom-dumbos-tweaks-lmk-zram-bt-blur.patch` — Matikan UI blur, zRAM 75% LZ4 tanpa eMMC backingdev, `ro.lmk.kill_heaviest_task=false`, `swap_free_low_percentage=10`, `upgrade_pressure=100`, `use_freezer=true`, `bluetooth.hci.erroneous_data_reporting.enabled=false`, `config_zramWriteback=false`.
- `0003-blossom-underclock-opsi-a-powerhint-and-eem-uv.patch` — Terapkan Underclock Opsi A (`policy0`/PPM `0` = `1617000`, `policy4`/PPM `1` = `1050000`) di `configs/powerhint.json` + `init.blossom.power.rc`, jinakkan boost `LAUNCH`/`INTERACTION`, set `schedutil` eco tunables & EEM UV `-4` (`-25 mV`) pasca `sys.boot_completed=1`, matikan `systracker`, dan balik `cpuset` `background` -> `4-7` (Little).

---

## 4. Hipotesis yang Sudah Digugurkan (Ruled-Out)

- *Memakai `-m lineage-ul.xml` bekas `hammerhead` di `/serverhive5/eiarf/dumbos-13`:* **DIGUGURKAN.** `blossom` adalah Linux 4.19 Treble; wajib `-m default.xml`.
- *Menjalankan build `-user` dengan `SELINUX_IGNORE_NEVERALLOWS := true`:* **DIGUGURKAN.** Diblokir keras oleh `system/sepolicy/Android.mk:85` pada Android 13.
- *Mengandalkan `blossom_defconfig` stok `jonjeexe` untuk zRAM LZ4:* **DIGUGURKAN.** `CONFIG_CRYPTO_LZ4=y` belum diset sehingga `comp_algorithm lz4` akan gagal diam-diam.
- *Memakai `CROSS_COMPILE_ARM32=arm-linux-gnueabi-` di `build_kernel.sh`:* **DIGUGURKAN.** Tidak terinstall di server dan `vdso32/Makefile` memakai `CROSS_COMPILE_COMPAT=arm-linux-androideabi-`.
- *Memakai governor polling non-EAS (`conservative`/`ondemand`) atau mematikan `lmkd` total:* **DIGUGURKAN.** Merusak EAS/SSPM & risiko kernel OOM kill `system_server`.

---

## 5. Bukti Audit Terakhir

- **Audit Pre-Flight Menyeluruh (2026-12-04 21:05 WIB):**
  - XML manifest valid & 0 duplikat path terhadap `DumbOS-ROM/android@lineage-20.0` (`default.xml`).
  - Semua 4 script shell lolos `bash -n` & line ending `LF`.
  - Toolchain server (`clang-r450784d`, `aarch64-linux-android-4.9`, `arm-linux-androideabi-4.9`) & state `/serverhive5/eiarf` terverifikasi langsung via SSH.
  - **Uptime Uji Perangkat:** *(Menunggu eksekusi build setelah persetujuan user)*
