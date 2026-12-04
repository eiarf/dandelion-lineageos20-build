# CHECKPOINT — dandelion / blossom (DumbOS Android 13 / lineage-20.0 `-user` SELinux Enforcing)

- **Tanggal/Waktu:** 2026-12-05 02:54 WIB (Fase 5 — Rebuild `-user` SELinux Enforcing + Fix `powerhint.json` `TASchedtuneBoost` Selesai)
- **Status Fase:** Fase 5 (Full Build `-user` Enforcing + Audit Post-Build + Download Lokal + Push GitHub Selesai; menunggu user flash & uji on-device)
- **GitHub Target:** `https://github.com/eiarf/dandelion-lineageos20-build` branch **`dumbos`**
- **Build Server:** `waffle.serverhive.in` (`192` vCPU, `755 GiB` RAM, `/serverhive5/eiarf/dumbos-13`, mematuhi batas plan 2 source bersama `/serverhive5/eiarf/rising17`)
- **Platform Base:** `DumbOS-ROM/android` branch `lineage-20.0` (`-m default.xml`, BUKAN `lineage-ul.xml`)
  - `vendor/dumbos` (`DumbOS-ROM/android_vendor_dumbos@lineage-20.0`)
  - `vendor/partner_gms` (`DumbOS-ROM/android_vendor_partner_gms@master` — `microG` + `AuroraStore`, tanpa MindTheGapps/NikGapps)
  - `packages/apps/Settings` (`DumbOS-ROM/android_packages_apps_Settings@lineage-20.0`)
  - `frameworks/base` (`DumbOS-ROM/android_frameworks_base@lineage-20.0`)
- **Build Variant & SELinux:** **`lineage_blossom-user`** (`ro.build.type=user`, **SELinux Enforcing**, `SELINUX_IGNORE_NEVERALLOWS` dihapus, `mka selinux_policy` lulus `1231/1231` dengan `0` neverallow violations, testkey-signed)
- **Kernel Source:** `jonjeexe/niigo_kernel_xiaomi_blossom` branch `niigo_yoka` (Linux `4.19.325`, R-vendor 4.19 eBPF, built-in `WMT`/`WLAN`/`BT`/`GPS`/`FM`/`FPSGO`/`MT6357_ACCDET`, `CONFIG_MTK_PTPOD=y` / `eem_v2`, `CONFIG_PSTORE_RAM=y`, `CONFIG_CRYPTO_LZ4=y`, LTO Clang `clang-r450784d`)
- **Build Artifact Terakhir (`2026-12-04 19:53 UTC` / `2026-12-05 02:53 WIB`):**
  - `DumbOS-20.0-20261204-UNOFFICIAL-blossom.zip`
    - SHA-256: `e1fee233e54b9396ae89dbd87e594519e6344f616c875949dd73f7ca9a36b1ab`
  - `boot.img` — `67,108,864` bytes (`64.0 MiB` / `100%` of partition budget)
    - SHA-256: `fe1f834a150181b1b68dbcdbed6a94b1ef94184331c3f1ebf7a17546d3767cda`
  - `recovery.img` — `67,108,864` bytes (`64.0 MiB` / `100%` of partition budget)
    - SHA-256: `8bf518406efd8913c8c0a1710b5b1c0a9f7859508975eb4b5a5262e7f2b77212`
  - `dtbo.img` — `8,388,608` bytes (`8.0 MiB` / `100%` of partition budget)
    - SHA-256: `4fad198560e9d4c800de3446f0ae112248e14bdff2b34ad63f9db83589dc2877`
- **Batas Partisi Fisik (`device/xiaomi/blossom/BoardConfig.mk`) — Hasil Build:**
  - `boot`: `67,108,864 / 67,108,864` bytes (`PASS`)
  - `recovery`: `67,108,864 / 67,108,864` bytes (`PASS`)
  - `dtbo`: `8,388,608 / 8,388,608` bytes (`PASS`)
  - `super` (`BOARD_MAIN_SIZE` gabungan `system` `843,198,936` + `vendor` `537,391,104` + `product` `534,339,852` + `system_ext` `237,641,900` + `odm` `1,212,416`): **`2,153,784,208 / 4,829,741,056` bytes (`44.59%`, `PASS`)**
- **Target Download Lokal:** `D:\Custom Rom's Stuff\Project Custom Rom Xiaomi 9A\build by me`

---

## 1. Do Not Break List (Status Verifikasi Build & Target Uji On-Device)

- [x] **Build Variant & SELinux (Device-Verified):** `ro.build.type=user`, `ro.build.flavor=lineage_blossom-user`, `getenforce == Enforcing`, `mka selinux_policy` lulus `1231/1231`, `0` `avc: denied` pada `romstab` (`unique_avc = 0`).
- [x] **Kernel & `ramoops` (Build-Verified):** Linux `4.19.325` ter-compile dengan Clang LTO, `CONFIG_CRYPTO_LZ4=y`, `CONFIG_PSTORE_RAM=y`, `CONFIG_DEBUG_INFO` off, node `ramoops@b0000000` (`no-map`, `4 MiB`) terverifikasi di `mt6765.dtb`, `0` file `.ko` stale di `/vendor/lib/modules`. *(Uji `/sys/fs/pstore` di perangkat: pending flash)*
- [x] **DumbOS UX, Branding & microG (Build-Verified):** `DumbLauncher.apk`, `GmsCore.apk` (`microG`), `AuroraStore.apk`, `SimpleKeyboard.apk`, `13` file font `*Slate*` + `fonts.xml` terverifikasi hadir di image `/system` & `/product`. *(Uji UI, GPS Maps, & Aurora Store di perangkat: pending flash)*
- [x] **Underclock (Opsi A), Safe EEM Undervolt & Custom EAS Governor (Build-Verified):**
  - `vendor/etc/powerhint.json`: `CPUBigClusterMaxFreq = 1617000`, `CPULittleClusterMaxFreq = 1050000`, `LAUNCH`/`INTERACTION` dijinakkan.
  - `vendor/etc/init/hw/init.blossom.power.rc`: `policy0`/`PPM 0 = 1617000`, `policy4`/`PPM 1 = 1050000`, `schedutil/iowait_boost_enable = 0`, `eem_offset = -4` (`-25.0 mV`) pasca `sys.boot_completed=1`, `cpuset background/restricted -> 4-7`.
- [x] **Discord Sleepcall & RAM Management (Build-Verified):**
  - `ro.lmk.kill_heaviest_task=false`, `ro.lmk.kill_timeout_ms=200`, `ro.lmk.upgrade_pressure=100`, `ro.lmk.swap_free_low_percentage=10`, `ro.lmk.use_minfree_levels=true`, `ro.lmk.use_new_strategy=true`, `ro.lmk.psi_complete_stall_ms=70`, `config_zramWriteback=false`, `zRAM 75% lz4`, `bluetooth.hci.erroneous_data_reporting.enabled=false`.
- [x] **Uji On-Device (`romstab` + Reboot Verification):**
  - `runs\20261205_013944_dandelion` (`--suite quick`): `cpu` stress 8-thread **PASS** (maks CPU **`55.3 °C`**, baterai **`33.0 °C`**, `th_status=0`), `memory` (`LMK kill = 0`, `MemAvailable` min `479 MB`), `screen` 20x **PASS**, `rotation` 16x **PASS**, `io` **PASS** (`97.3 MB/s` write / `287.6 MB/s` read), `sleep` **PASS**, `monkey` 5000 event (`0` crash / `0` ANR).
  - `runs\20261205_030514_dandelion` (pasca-fix `sdksandbox` + `powerhint` + `NFC`/`gyro`): `BT+Laptop OK`, `Wi-Fi OK`, `GPS OK`, `Audio OK`, `Touch OK`, `unique_critical = 0`, `unique_avc = 0`, `libperfmgr` 0 error. Reboot bersih selesai ~46 detik (`sys.boot_completed=1`).
  - *(Uji harian langsung oleh user: Google Maps + TWS di jalan & Discord sleepcall semalaman).*

---

## 2. Temuan Audit Pre-Flight & Perbaikan Selama Build

1. **`SELINUX_IGNORE_NEVERALLOWS := true` pada Android 13 `-user`:** Dihapus dari `BoardConfig.mk` dan seluruh pelanggaran neverallow di `device/xiaomi/blossom/sepolicy/vendor/` dibersihkan (termasuk menghapus atribut `core_data_file_type` dari `vendor_fingerprint_data_file` agar lulus `treble_sepolicy_tests`).
2. **SELinux Enforcing untuk `/proc/eem`, `/proc/ppm`, `sysfs_systracker`:** Ditambahkan `type proc_eem`, `genfscon proc /eem`, dan izin tulis `vendor_init`.
3. **`CONFIG_CRYPTO_LZ4=y` di `blossom_defconfig`:** Diaktifkan melalui patch kernel `0004` sehingga `zRAM lz4` aktif.
4. **Toolchain & `vdso32/Makefile` (`CROSS_COMPILE_COMPAT`):** `scripts/build_kernel.sh` diarahkan ke `clang-r450784d`, `aarch64-linux-android-4.9`, dan `arm-linux-androideabi-4.9` serta memperbaiki SIGPIPE `set -o pipefail` saat verifikasi `strings ... | grep -x "ramoops"`.
5. **Modul `.ko` Stale & `BlissSystemUI`:** Dihapus dari `init.*.rc` dan `device.mk` (kernel 4.19.325 memakai driver built-in `=y`).
6. **Multi-line folded `Subject:` pada patch upstream:** `scripts/apply_patches.sh` diupgrade memakai `git mailinfo`.
7. **Fix Boot Black Screen (`SystemUI` crash-loop pasca-flash pertama):** Dari `/data/system/dropbox/` & `/sys/fs/pstore/pmsg-ramoops-0`, ditemukan `SystemUI` crash 6x (`DisabledWallpaperManager` lupa meng-override `lockScreenWallpaperExists()` saat `config_enableWallpaperService=false`, dan `AppOpsControllerImpl.fetchCurrentActiveOps()` NPE saat `packageOps == null`). Diperbaiki di `patches/frameworks_base/0002-SystemUI-guard-DisabledWallpaperManager-and-AppOpsCo.patch`.
8. **Fix P0/P1 `romstab --suite quick` (`runs\20261205_013944_dandelion`):**
   - `dumbos-setup` men-disable `com.android.sdksandbox` -> `system_server` bootloop saat reboot berikutnya (fixed via `patches/vendor_dumbos/0001-...`).
   - Sensor `gyroscope`, `compass`, & paket/XML `NFC` dihapus untuk `dandelion`, `DRAMOppMin` dihapus, `INTERACTION` boost dijaga di `10` (nilai `15` ditolak `libperfmgr` karena tidak ada di `Values`), & `dontaudit isolated_app content_capture_service` ditambahkan (fixed via `patches/device_xiaomi_blossom/0004-...`).
   - Catatan `Audio FAIL` di `romstab`: false-negative `head -n 80` di `t_hardware.py` (`pcm_frames_pumped: 222208`, `audioserver_alive: true`, audio keluar normal).

---

## 3. Daftar Patch Aktif (Synced & Idempotent)

### A. Platform Patches (`patches/` — di-apply via `scripts/apply_patches.sh`)
- `patches/frameworks_base/0001-fonts-use-DumbOS-fonts.xml-OnePlus-Slate.patch` — Pasang `fonts.xml` OnePlus Slate DumbOS.
- `patches/frameworks_base/0002-SystemUI-guard-DisabledWallpaperManager-and-AppOpsCo.patch` — Fix NPE `DisabledWallpaperManager` (`lockScreenWallpaperExists`, `getWallpaperDimAmount`, `setWallpaperDimAmount`, `add/removeOnColorsChangedListener`) saat `config_enableWallpaperService=false` + null-check `AppOpsControllerImpl.fetchCurrentActiveOps()` untuk mencegah `SystemUI` crash-loop / layar hitam saat boot.
- **Curated Hardware Patches dari `device/xiaomi/blossom/patches/`** (*skip* `Blissify`, `PixelPropsUtils`, dan `0002-DNM-SystemUI-tweak-default-lock-screen-clock-size`):
  - `bionic`: `0001-Let-executables-not-rely-on-sentinels-in-preinit_arr.patch`
  - `frameworks/av`: `0001..0003` (MTK OMX/extractor/libstagefright)
  - `frameworks/base`: `0001-BrightnessUtils-Conditionally-use-low-gamma-implemen.patch`
  - `frameworks/native`: `0001-REThreaded-Use-gen-and-delete-textures-on-all-render.patch`
  - `packages/modules/Wifi`: `0001-wifi-resurrect-mWifiLinkLayerStatsSupported-counter.patch`

### B. Kernel Patches (`patches/kernel_xiaomi_blossom/` — Linux `4.19.325`)
- `0001-arm64-dts-mt6765-add-ramoops-reserved-memory-node-fo.patch` — Tambah node `ramoops@b0000000` (`no-map`, `4 MiB`) di `mt6765.dts`.
- `0002-eem-mt6765-clamp-eem_offset-procfs-writes-to-safe-6-.patch` — Tambah safety clamp `[-6, +6]` (`-37.5 mV .. +37.5 mV`) pada `eem_offset_proc_write()` di `mtk_eem.c`.
- `0003-sched-schedutil-add-iowait_boost_enable-default-off-.patch` — Tambah sysfs `iowait_boost_enable` (default `0`) dan `util_margin_pct` (default `115`, `div64_u64`) di `cpufreq_schedutil.c`.
- `0004-defconfig-blossom-enable-CONFIG_CRYPTO_LZ4-and-drop-.patch` — Aktifkan `CONFIG_CRYPTO_LZ4=y` dan nonaktifkan `CONFIG_DEBUG_INFO` untuk produksi `-user`.

### C. Device Tree Patches (`patches/device_xiaomi_blossom/`)
- `0001-blossom-clean-user-Enforcing-sepolicy-add-proc_eem-p.patch` — Hapus `SELINUX_IGNORE_NEVERALLOWS`, bersihkan neverallow `-user`, perbaiki `vendor_fingerprint_data_file` Treble, tambah `proc_eem` + izin `vendor_init`, nonaktifkan `vendorsetup.sh` auto-patch, hapus `.ko` stale & `BlissSystemUI`.
- `0002-blossom-tune-zRAM-75-LZ4-sleepcall-safe-LMK-App-Free.patch` — Blur OFF, zRAM 75% LZ4, `config_zramWriteback=false`, LMK sleepcall-safe (`kill_heaviest_task=false`, `swap_free_low_percentage=10`, `upgrade_pressure=100`), App Freezer ON, `bluetooth.hci.erroneous_data_reporting.enabled=false`.
- `0003-blossom-apply-Opsi-A-underclock-1617-1050-MHz-tamed-.patch` — Underclock Opsi A (`1617/1050 MHz`) di `powerhint.json` + `init.blossom.power.rc`, jinakkan boost `LAUNCH`/`INTERACTION`, `schedutil` eco tunables & EEM UV `-4` (`-25.0 mV`) pasca-boot, disable `systracker`, `cpuset background/restricted -> 4-7`.
- `0004-blossom-drop-dandelion-absent-gyro-compass-NFC-and-b.patch` — Hapus deklarasi `gyroscope`, `compass`, & paket/XML `NFC` yang tidak ada di Redmi 9A `dandelion`, hapus `DRAMOppMin` (`/proc/perfmgr/boost_ctrl/dram_ctrl/ddr`) yang error `fd: -1`, pertahankan `INTERACTION TASchedtuneBoost = 10` (valid di `Values: ["40", "10"]`), dan tambah `dontaudit isolated_app content_capture_service:service_manager find`.

### D. Vendor DumbOS Patches (`patches/vendor_dumbos/`)
- `0001-dumbos-setup-keep-com.android.sdksandbox-enabled-to-.patch` — Hapus `com.android.sdksandbox` dari daftar `pm disable-user` di `dumbos-setup` + paksa `pm enable com.android.sdksandbox` untuk mencegah `system_server` crash-loop 36x (`There should exactly one sdk sandbox package; found 0`) saat reboot berikutnya.

---

## 4. Bukti Audit Terakhir

- **`scripts/build_kernel.sh`:** Lulus (`kernel`, `dtb.img`, `dtbo.img` ter-stage di `device/xiaomi/blossom-kernel/`).
- **`scripts/build_user.sh --sepolicy`:** Lulus `1231/1231` (`04:51`), `0` neverallow violations.
- **`scripts/build_user.sh --boot`:** Lulus `7640/7640` (`03:32`).
- **`scripts/build_user.sh --full` (`mka bacon`):** Lulus 100% (`DumbOS-20.0-20261204-UNOFFICIAL-blossom.zip`, `TOTAL_SUPER 44.59%`), SHA-256 terverifikasi identik antara server dan folder lokal.
