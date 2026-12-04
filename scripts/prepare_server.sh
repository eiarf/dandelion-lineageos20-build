#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Server Preparation & Multi-Device Hygiene — waffle.serverhive.in
# Complies with Guideline Rule 14 (Multi-Device Hygiene) & ServerHive 2-source limit:
#   - Reuses /serverhive5/eiarf/dumbos-13 (leaves /serverhive5/eiarf/rising17 untouched)
#   - Removes leftover hammerhead manifests, device/kernel/vendor dirs & out/
#   - Switches manifest from lineage-ul.xml -> default.xml (standard DumbOS A13)
#   - Installs local_manifests/blossom_dumbos.xml and runs clean repo sync
# ==============================================================================

TOP="${1:-/serverhive5/eiarf/dumbos-13}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST_SRC="$(cd "$SCRIPT_DIR/.." && pwd)/local_manifests/blossom_dumbos.xml"
SYNC_JOBS="${SYNC_JOBS:-16}"

if [[ ! -f "$MANIFEST_SRC" ]]; then
    echo "[ERROR] Missing manifest: $MANIFEST_SRC"
    exit 1
fi

mkdir -p "$TOP"
cd "$TOP"

echo "==> [Rule 14] Cleaning previous device (hammerhead) artifacts from $TOP"
rm -f .repo/local_manifests/hammerhead.xml
rm -rf out/target/product/hammerhead
rm -rf device/lge kernel/lge vendor/lge

echo "==> Resetting any dirty commits from previous UL build before manifest switch"
if [[ -d ".repo" ]]; then
    repo forall -c 'git am --abort 2>/dev/null || true; git reset --hard HEAD; git clean -fdx' || true
fi

echo "==> Re-initializing DumbOS Android 13 standard manifest (lineage-20.0, default.xml)"
repo init -u https://github.com/DumbOS-ROM/android.git -b lineage-20.0 -m default.xml --git-lfs --depth=1

echo "==> Installing isolated local manifest: blossom_dumbos.xml"
mkdir -p .repo/local_manifests
cp "$MANIFEST_SRC" .repo/local_manifests/blossom_dumbos.xml

echo "==> Syncing sources (-j${SYNC_JOBS})"
repo sync -c -j"$SYNC_JOBS" --force-sync --no-clone-bundle --no-tags

echo "==> Pre-Flight Verification: checking vendor blobs & kernel source"
test -f "$TOP/vendor/xiaomi/blossom/blossom-vendor.mk"
test -f "$TOP/vendor/xiaomi/blossom/BoardConfigVendor.mk"
test -f "$TOP/kernel/xiaomi/blossom/arch/arm64/configs/blossom_defconfig"
test -f "$TOP/device/xiaomi/blossom/BoardConfig.mk"

echo "==> Server tree is clean, synced, and verified for blossom (DumbOS 20.0)."
