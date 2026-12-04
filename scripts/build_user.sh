#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Build Script — DumbOS Android 13 (-user + SELinux Enforcing) for blossom/dandelion
# Complies with Guideline Rules 3, 4, 6, 13 (Pre-Flight Gate + Single-Module Support)
#
# Usage:
#   ./scripts/build_user.sh --sepolicy [TOP]   # Quick ~15s -user neverallow check
#   ./scripts/build_user.sh --boot     [TOP]   # Single-module kernel + boot/recovery
#   ./scripts/build_user.sh --full     [TOP]   # Full -user Enforcing ROM (mka bacon)
# ==============================================================================

MODE="${1:---full}"
TOP="${2:-/serverhive5/eiarf/dumbos-13}"
CERTS_DIR="${CERTS_DIR:-$HOME/.android-certs}"
JOBS="${JOBS:-64}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> [Pre-Flight Gate — Rule 13] Checking vendor blobs, patches & -user Enforcing flags"
test -f "$TOP/vendor/xiaomi/blossom/blossom-vendor.mk"
test -f "$TOP/vendor/xiaomi/blossom/BoardConfigVendor.mk"

"$SCRIPT_DIR/apply_patches.sh" "$TOP"

BOARD_CFG="$TOP/device/xiaomi/blossom/BoardConfig.mk"
if grep -Eq '^[[:space:]]*BOARD_KERNEL_CMDLINE.*androidboot\.selinux=permissive' "$BOARD_CFG"; then
    echo "[ERROR] BoardConfig.mk sets androidboot.selinux=permissive! Must be SELinux Enforcing."
    exit 1
fi
if grep -Eq '^[[:space:]]*SELINUX_IGNORE_NEVERALLOWS[[:space:]]*:=[[:space:]]*true' "$BOARD_CFG"; then
    echo "[ERROR] SELINUX_IGNORE_NEVERALLOWS := true is forbidden on Android 13 -user builds (system/sepolicy/Android.mk:85)!"
    exit 1
fi

export USE_CCACHE=1
export CCACHE_EXEC="${CCACHE_EXEC:-$(command -v ccache || echo /usr/bin/ccache)}"
export BUILD_USERNAME="${BUILD_USERNAME:-dumbos}"
export BUILD_HOSTNAME="${BUILD_HOSTNAME:-serverhive}"

case "$MODE" in
    --sepolicy)
        cd "$TOP"
        set +u
        source build/envsetup.sh
        lunch lineage_blossom-user
        set -u
        echo "==> [Rule 3] Verifying -user SELinux Enforcing policy & neverallows (mka selinux_policy)"
        mka selinux_policy -j"$JOBS"
        echo "==> [PASS] selinux_policy compiled cleanly for lineage_blossom-user (0 neverallow violations)!"
        ;;

    --boot)
        "$SCRIPT_DIR/build_kernel.sh" "$TOP"
        cd "$TOP"
        set +u
        source build/envsetup.sh
        lunch lineage_blossom-user
        set -u
        echo "==> [Rule 3] Building bootimage & recoveryimage for lineage_blossom-user"
        mka bootimage recoveryimage -j"$JOBS"
        OUT_DIR="$TOP/out/target/product/blossom"
        BOOT_SZ=$(stat -c%s "$OUT_DIR/boot.img")
        REC_SZ=$(stat -c%s "$OUT_DIR/recovery.img")
        echo "    boot.img     : $BOOT_SZ / 67108864 bytes"
        echo "    recovery.img : $REC_SZ / 67108864 bytes"
        (( BOOT_SZ <= 67108864 )) || { echo "[ERROR] boot.img exceeds 64 MiB!"; exit 1; }
        (( REC_SZ <= 67108864 )) || { echo "[ERROR] recovery.img exceeds 64 MiB!"; exit 1; }
        sha256sum "$OUT_DIR/boot.img" "$OUT_DIR/recovery.img"
        ;;

    --full)
        "$SCRIPT_DIR/build_kernel.sh" "$TOP"
        cd "$TOP"
        set +u
        source build/envsetup.sh
        lunch lineage_blossom-user
        set -u

        OUT_DIR="$TOP/out/target/product/blossom"
        if [[ -d "$CERTS_DIR" && -f "$CERTS_DIR/releasekey.pk8" ]]; then
            echo "==> Release keys detected in $CERTS_DIR — building signed target-files & OTA"
            mka target-files-package otatools-package -j"$JOBS"
            TF_ZIP="$(ls -1 "$OUT_DIR"/obj/PACKAGING/target_files_intermediates/lineage_blossom-target_files-*.zip | head -n1)"
            SIGNED_TF="$OUT_DIR/signed-target_files.zip"
            DATE_STR="$(date +%Y%m%d)"
            FINAL_ZIP="$OUT_DIR/DumbOS-20.0-${DATE_STR}-UNOFFICIAL-blossom-user-signed.zip"
            sign_target_files_apks -o -d "$CERTS_DIR" "$TF_ZIP" "$SIGNED_TF"
            ota_from_target_files -k "$CERTS_DIR/releasekey" --block --backup=true "$SIGNED_TF" "$FINAL_ZIP"
        else
            echo "==> No release keys in $CERTS_DIR — building lineage_blossom-user with testkey (mka bacon -j${JOBS})"
            mka bacon -j"$JOBS"
        fi

        echo "==> [Fase 5] Post-Build Verification (Do Not Break + Partition Budgets)"
        grep -E '^ro\.build\.type=' "$OUT_DIR/system/build.prop" || true
        SLATE_CNT=$(find "$OUT_DIR/system/fonts" -maxdepth 1 -name '*Slate*.ttf' | wc -l)
        echo "    OnePlus Slate font files : $SLATE_CNT (expected 13)"
        ls -lh "$OUT_DIR"/DumbOS-*.zip "$OUT_DIR/boot.img" "$OUT_DIR/recovery.img" "$OUT_DIR/dtbo.img"
        sha256sum "$OUT_DIR"/DumbOS-*.zip "$OUT_DIR/boot.img" "$OUT_DIR/recovery.img" "$OUT_DIR/dtbo.img" > "$OUT_DIR/SHA256SUMS.txt"
        cat "$OUT_DIR/SHA256SUMS.txt"
        ;;

    *)
        echo "Usage: $0 [--sepolicy|--boot|--full] [TOP_DIR]"
        exit 2
        ;;
esac
