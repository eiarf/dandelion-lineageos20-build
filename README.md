# DumbOS Android 13 (`lineage-20.0`) — Xiaomi Redmi 9A (`dandelion` / `blossom`)

Repository manifest, patch idempotent, script build kernel & ROM **`-user` SELinux Enforcing**, dan `CHECKPOINT.md` untuk **DumbOS Android 13 (`lineage-20.0`)** pada **Xiaomi Redmi 9A (`dandelion` / unified tree `blossom`, MediaTek Helio G25 / MT6762G)**.

## Profil Konfigurasi Terpilih
- **Varian Build:** `lineage_blossom-user` (**USER build + SELinux Enforcing**)
- **Google Services:** **`microG` + `AuroraStore`** bawaan DumbOS (tanpa MindTheGapps/NikGapps)
- **Underclock (Opsi A):** Big (`policy0`, PPM `0`) max **`1617 MHz`** (OPP 9) | Little (`policy4`, PPM `1`) max **`1050 MHz`** (OPP 8)
- **Safe Undervolt:** MediaTek EEM **`-4` step (`-25.0 mV`)** diterapkan setelah `sys.boot_completed=1`, hardware-clamped >= `600 mV` (`VMIN`), dengan guard kernel `[-6..+6]` & SELinux `proc_eem` Enforcing-clean
- **CPU Governor:** Enhanced EAS-native `schedutil` (`iowait_boost_enable=0`, margin efisien, rate-limit per cluster)
- **Sleepcall Discord & Navigasi Maps + BT TWS:** `zRAM 75%` LZ4 (`CONFIG_CRYPTO_LZ4=y`, tanpa writeback eMMC), `ro.lmk.kill_heaviest_task=false`, Cached App Freezer ON, Bluetooth HCI stability fix

## Struktur Folder
- `local_manifests/blossom_dumbos.xml` — Local manifest terisolasi (Rule 12, 0 konflik dengan `DumbOS-ROM/android@lineage-20.0`).
- `patches/` — Seluruh patch platform, device tree, dan kernel dalam format `git format-patch` (idempotent).
- `scripts/prepare_server.sh` — Higiene server multi-device (Rule 14) & sync tree `DumbOS-ROM/android@lineage-20.0` (`default.xml`).
- `scripts/apply_patches.sh` — Patch applier idempotent berbasis `git mailinfo` + filter *curated* hardware patches `blossom`.
- `scripts/build_kernel.sh` — Build kernel Linux `4.19.325` memakai Clang & GCC prebuilt AOSP + verifikasi parity flag (`SELINUX`, `CRYPTO_LZ4`, `PTPOD`, `PSTORE_RAM`, `ramoops` DTB).
- `scripts/build_user.sh` — Build gate `-user` SELinux Enforcing (`--sepolicy` -> `--boot` -> `--full`).
- `CHECKPOINT.md` — Single Source of Truth (budget partisi, Do Not Break List, hasil audit pre-flight, patch aktif, ruled-out hypotheses).
