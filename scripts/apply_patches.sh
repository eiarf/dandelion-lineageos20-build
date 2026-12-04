#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Idempotent Patch Applier — DumbOS Android 13 (dandelion / blossom, -user Enforcing)
# Complies with Guideline Rules 4, 11, 12, 13:
#   - Uses `git mailinfo` to parse folded/multi-line & double-spaced Subject headers
#   - Supports git format-patch (git am --3way) with raw git diff fallback
#   - Applies curated blossom hardware patches ONLY (never Blissify/SystemUI bloat)
#   - Exits non-zero on any failure (Pre-Flight Gate before mka)
# ==============================================================================

TOP="${1:-/serverhive5/eiarf/dumbos-13}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCH_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)/patches"

extract_patch_subject() {
    local patch="$1"
    local subj=""
    if grep -q '^From ' "$patch" || grep -q '^Subject:' "$patch"; then
        subj="$(git mailinfo /dev/null /dev/null < "$patch" 2>/dev/null | sed -n 's/^Subject: //p' | head -n1 | tr -d '\r' || true)"
    fi
    if [[ -z "$subj" ]]; then
        subj="$(grep -m1 '^Subject:' "$patch" | sed -E 's/^Subject:[[:space:]]+(\[PATCH[^]]*\][[:space:]]+)?//' | tr -d '\r' || true)"
    fi
    if [[ -z "$subj" ]]; then
        subj="Apply $(basename "$patch")"
    fi
    printf '%s' "$subj"
}

apply_single_patch() {
    local repo_dir="$1"
    local rel="$2"
    local patch="$3"
    local subj

    subj="$(extract_patch_subject "$patch")"

    if git -C "$repo_dir" log -n 60 --format=%s | grep -Fxq "$subj"; then
        echo "  [SKIP] Already applied in $rel: $subj"
        return 0
    fi

    echo "  [APPLY] $rel <- $(basename "$patch") ($subj)"
    if grep -q '^From ' "$patch"; then
        if git -C "$repo_dir" am --3way "$patch"; then
            return 0
        fi
        git -C "$repo_dir" am --abort || true
        echo "  [FALLBACK] git am failed, retrying via git apply --index + commit..."
    fi

    if git -C "$repo_dir" apply --check "$patch" 2>/dev/null; then
        git -C "$repo_dir" apply --index "$patch"
        git -C "$repo_dir" commit -m "$subj"
        return 0
    fi

    if git -C "$repo_dir" apply --3way --index "$patch"; then
        git -C "$repo_dir" commit -m "$subj"
        return 0
    fi

    echo "[ERROR] Failed to apply patch: $patch -> $rel"
    return 1
}

echo "==> Applying DumbOS + Blossom patches into: $TOP"

# 1. Project-local idempotent patches (patches/<repo_key>/*.patch)
declare -A REPO_MAP=(
    ["device_xiaomi_blossom"]="device/xiaomi/blossom"
    ["kernel_xiaomi_blossom"]="kernel/xiaomi/blossom"
    ["frameworks_base"]="frameworks/base"
    ["frameworks_av"]="frameworks/av"
    ["frameworks_native"]="frameworks/native"
    ["bionic"]="bionic"
    ["packages_modules_Wifi"]="packages/modules/Wifi"
    ["system_sepolicy"]="system/sepolicy"
    ["vendor_dumbos"]="vendor/dumbos"
    ["vendor_partner_gms"]="vendor/partner_gms"
)

for key in \
    device_xiaomi_blossom \
    kernel_xiaomi_blossom \
    frameworks_base \
    frameworks_av \
    frameworks_native \
    bionic \
    packages_modules_Wifi \
    system_sepolicy \
    vendor_dumbos \
    vendor_partner_gms
do
    rel="${REPO_MAP[$key]}"
    repo_dir="$TOP/$rel"
    pdir="$PATCH_ROOT/$key"
    [[ -d "$pdir" ]] || continue
    shopt -s nullglob
    patches=("$pdir"/*.patch)
    shopt -u nullglob
    (( ${#patches[@]} > 0 )) || continue

    if [[ ! -d "$repo_dir/.git" && ! -f "$repo_dir/.git" ]]; then
        echo "[ERROR] Missing git repository: $repo_dir"
        exit 1
    fi

    for patch in "${patches[@]}"; do
        apply_single_patch "$repo_dir" "$rel" "$patch"
    done
done

# 2. Curated upstream blossom hardware patches ONLY
#    Explicitly EXCLUDES:
#      - patches/packages/apps/Blissify/* (not in DumbOS)
#      - patches/frameworks/base/0002-DNM-SystemUI-tweak-default-lock-screen-clock-size.patch (conflicts with DumbOS lockscreen)
#      - patches/frameworks/base/0003-PixelPropsUtils-Update-Spoof-fingerprint.patch (not in DumbOS)
BLOSSOM_UPSTREAM_PATCHES="$TOP/device/xiaomi/blossom/patches"
if [[ -d "$BLOSSOM_UPSTREAM_PATCHES" ]]; then
    echo "==> Applying curated upstream blossom hardware patches"
    CURATED_LIST=(
        "bionic:bionic/0001-Let-executables-not-rely-on-sentinels-in-preinit_arr.patch"
        "frameworks/av:frameworks/av/0001-media-Import-extractor-changes-from-t-alps-q0.mp1-V9.patch"
        "frameworks/av:frameworks/av/0002-media-Import-codecs-omx-changes-from-t-alps-q0.mp1-V.patch"
        "frameworks/av:frameworks/av/0003-selene-media-libstagefright-Limit-max-width-height-t.patch"
        "frameworks/base:frameworks/base/0001-BrightnessUtils-Conditionally-use-low-gamma-implemen.patch"
        "frameworks/native:frameworks/native/0001-REThreaded-Use-gen-and-delete-textures-on-all-render.patch"
        "packages/modules/Wifi:packages/modules/Wifi/0001-wifi-resurrect-mWifiLinkLayerStatsSupported-counter.patch"
    )
    for item in "${CURATED_LIST[@]}"; do
        rel="${item%%:*}"
        pfile="$BLOSSOM_UPSTREAM_PATCHES/${item#*:}"
        repo_dir="$TOP/$rel"
        if [[ ! -f "$pfile" ]]; then
            echo "[ERROR] Expected upstream blossom hardware patch missing: $pfile"
            exit 1
        fi
        apply_single_patch "$repo_dir" "$rel" "$pfile"
    done
fi

# 3. Post-patch sanity check on upstream git conflict marker
FP_TE="$TOP/device/xiaomi/blossom/sepolicy/vendor/hal_fingerprint_default.te"
if [[ -f "$FP_TE" ]] && grep -q '<<<<<<<' "$FP_TE"; then
    echo "[ERROR] Unresolved conflict marker still present in $FP_TE"
    exit 1
fi

echo "==> ALL PATCHES APPLIED CLEANLY."
