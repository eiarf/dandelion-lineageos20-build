#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Dandelion / Blossom Lightweight Tweaks (LineageOS 20 / Android 13)
# Target: device/xiaomi/blossom
# Goals:
#   - Smoother UI & lower RAM/GPU usage (disable blur, tune zRAM/swappiness)
#   - Protect Discord sleepcall from aggressive LMK killing heaviest task
#   - Better battery life via Cached App Freezer & balanced schedutil tuning
# ==============================================================================

WORK_DIR="${1:-}"
if [[ -z "$WORK_DIR" || ! -d "$WORK_DIR/device/xiaomi/blossom" ]]; then
    echo "[ERROR] Invalid workdir or missing device/xiaomi/blossom in: '$WORK_DIR'"
    exit 1
fi

DEVICE_DIR="$WORK_DIR/device/xiaomi/blossom"
echo "==> Applying dandelion lightweight tweaks to $DEVICE_DIR"

# Reset previous local edits in device/xiaomi/blossom so tweaks are idempotent
git -C "$DEVICE_DIR" checkout -- .

# Fix upstream git conflict marker in hal_fingerprint_default.te
FP_TE="$DEVICE_DIR/sepolicy/vendor/hal_fingerprint_default.te"
if [[ -f "$FP_TE" ]] && grep -q '<<<<<<<' "$FP_TE"; then
    cat << 'EOF' > "$FP_TE"
typeattribute hal_fingerprint_default data_between_core_and_vendor_violators;

# Allow fingerprint HAL to setup fingerprint database files
allow hal_fingerprint_default vendor_fingerprint_data_file:dir rw_dir_perms;
allow hal_fingerprint_default vendor_fingerprint_data_file:file create_file_perms;

# Allow fingerprint HAL to create netlink_kobject_uevent_socket
allow hal_fingerprint_default self:netlink_kobject_uevent_socket create_socket_perms_no_ioctl;

vndbinder_use(hal_fingerprint_default)
add_hwservice(hal_fingerprint_default, hal_fingerprint_hwservice)
add_service(hal_fingerprint_default, vendor_fingerprint_service)

allow hal_fingerprint_default proc_ppm:dir r_dir_perms;
allow hal_fingerprint_default proc_ppm:file rw_file_perms;

allow hal_fingerprint_default sysfs_fingerprint:file rw_file_perms;
allow hal_fingerprint_default sysfs_fingerprint:dir r_dir_perms;
EOF
    echo "    [OK] Resolved upstream git conflict in sepolicy hal_fingerprint_default.te"
fi

# 1. Disable UI blur (saves GPU/RAM on PowerVR GE8320 + 2/3 GB RAM)
MK_FILE="$DEVICE_DIR/lineage_blossom.mk"
if [[ -f "$MK_FILE" ]]; then
    sed -i 's/^TARGET_SUPPORTS_BLUR := true/TARGET_SUPPORTS_BLUR := false/' "$MK_FILE"
    sed -i 's/^TARGET_ENABLE_BLUR := true/TARGET_ENABLE_BLUR := false/' "$MK_FILE"
    echo "    [OK] Disabled UI blur in lineage_blossom.mk"
fi

# 2. Tune zRAM in fstab (75% zRAM, remove slow eMMC backingdev writeback)
for fstab in "$DEVICE_DIR/rootdir/etc/fstab.mt6762" "$DEVICE_DIR/rootdir/etc/fstab.mt6765"; do
    if [[ -f "$fstab" ]]; then
        sed -i 's/zramsize=50%,zram_backingdev_size=512M,max_comp_streams=8/zramsize=75%,max_comp_streams=8/' "$fstab"
        echo "    [OK] Updated zRAM config in $(basename "$fstab")"
    fi
done

# 3. LMK, Cached App Freezer & Bluetooth HCI stability in vendor.prop
VENDOR_PROP="$DEVICE_DIR/vendor.prop"
if [[ -f "$VENDOR_PROP" ]]; then
    sed -i 's/^ro\.lmk\.kill_heaviest_task=true/ro.lmk.kill_heaviest_task=false/' "$VENDOR_PROP"
    if ! grep -q '^persist\.device_config\.activity_manager_native_boot\.use_freezer=' "$VENDOR_PROP"; then
        cat <<'EOF' >> "$VENDOR_PROP"

# Dandelion lightweight tweaks: freeze cached background apps (0% CPU)
persist.device_config.activity_manager_native_boot.use_freezer=true
EOF
    fi
    if grep -q '^bluetooth\.hci\.erroneous_data_reporting\.enabled=' "$VENDOR_PROP"; then
        sed -i 's/^bluetooth\.hci\.erroneous_data_reporting\.enabled=.*/bluetooth.hci.erroneous_data_reporting.enabled=false/' "$VENDOR_PROP"
    else
        cat <<'EOF' >> "$VENDOR_PROP"

# Disable HCI erroneous data reporting for MediaTek BT TWS/call stability
bluetooth.hci.erroneous_data_reporting.enabled=false
EOF
    fi
    echo "    [OK] Tuned LMK, App Freezer & BT HCI in vendor.prop"
fi

# 4. Tune swappiness, vfs_cache_pressure, schedutil & disable systracker in init.blossom.power.rc
POWER_RC="$DEVICE_DIR/rootdir/etc/init.blossom.power.rc"
if [[ -f "$POWER_RC" ]]; then
    sed -i 's|write /proc/sys/vm/swappiness 60|write /proc/sys/vm/swappiness 100|' "$POWER_RC"
    sed -i 's|write /proc/sys/vm/vfs_cache_pressure 130|write /proc/sys/vm/vfs_cache_pressure 100|' "$POWER_RC"
    sed -i 's|write /sys/devices/system/cpu/cpufreq/schedutil/up_rate_limit_us 500|write /sys/devices/system/cpu/cpufreq/schedutil/up_rate_limit_us 1000|' "$POWER_RC"
    sed -i 's|write /sys/devices/system/cpu/cpufreq/schedutil/down_rate_limit_us 20000|write /sys/devices/system/cpu/cpufreq/schedutil/down_rate_limit_us 25000|' "$POWER_RC"
    if ! grep -q 'systracker/tracker_run' "$POWER_RC"; then
        cat <<'EOF' >> "$POWER_RC"

    # Disable MediaTek systracker & cap perf CPU sampling overhead
    write /sys/bus/platform/drivers/systracker/tracker_run 0
    write /proc/sys/kernel/perf_cpu_time_max_percent 10
EOF
    fi
    echo "    [OK] Tuned swappiness, schedutil & systracker in init.blossom.power.rc"
fi

# 5. Debloat unused live wallpapers / screensavers (keep PiP & core apps intact)
REMOVE_MK="$DEVICE_DIR/remove_packages/Android.mk"
if [[ -f "$REMOVE_MK" ]] && ! grep -q 'LiveWallpapersPicker' "$REMOVE_MK"; then
    sed -i 's/YouTube$/YouTube \\\n    BasicDreams \\\n    LiveWallpapersPicker \\\n    PhotoTable/' "$REMOVE_MK"
    echo "    [OK] Added lightweight debloat entries in remove_packages/Android.mk"
fi

# 6. Unpin launcher from RAM & disable framework zRAM writeback (matches fstab)
OVERLAY_CFG="$DEVICE_DIR/rro_overlays/FrameworksResOverlayBlossom/res/values/config.xml"
if [[ -f "$OVERLAY_CFG" ]]; then
    sed -i 's|<bool name="config_pinnerHomeApp">true</bool>|<bool name="config_pinnerHomeApp">false</bool>|' "$OVERLAY_CFG"
    sed -i 's|<bool name="config_zramWriteback">true</bool>|<bool name="config_zramWriteback">false</bool>|' "$OVERLAY_CFG"
    echo "    [OK] Disabled launcher pinning & zRAM writeback in FrameworksResOverlayBlossom"
fi

# 7. Clean and fix applyPatches.sh for LineageOS (skip non-existent dirs like Blissify)
APPLY_PATCHES="$DEVICE_DIR/applyPatches.sh"
if [[ -f "$APPLY_PATCHES" ]]; then
    rm -rf "$DEVICE_DIR/patches/packages/apps/Blissify"
    cat << 'EOF' > "$APPLY_PATCHES"
#!/usr/bin/env bash
[ -z "$1" ] && echo "please specify patch dir" && exit 2

maindir=$(pwd)
patchesDir=$1

cd "$patchesDir"
find . -type f -name \*.patch | rev | cut -d/ -f2- | rev | uniq | cut -d/ -f2- > "$maindir/TMP_PATCHES"
cd "$maindir"
while read -r pdir; do
  if [ ! -d "$pdir" ]; then
    echo "Skipping non-existent dir: $pdir"
    continue
  fi
  cd "$pdir" && echo -e "\napplying patches to $pdir\n" || exit 1
  git am "$patchesDir/$pdir"/*.patch || while ! git am --skip ; do : ; done
  cd "$maindir"
done < "$maindir/TMP_PATCHES"
rm -f "$maindir/TMP_PATCHES"
exit 0
EOF
    chmod +x "$APPLY_PATCHES"
    echo "    [OK] Cleaned & fixed applyPatches.sh for LineageOS compatibility"
fi

# 8. Allocate reserved size and extra inodes for /product partition (NikGapps compatibility)
BOARD_CONFIG="$DEVICE_DIR/BoardConfig.mk"
if [[ -f "$BOARD_CONFIG" ]]; then
    cat << 'EOF' >> "$BOARD_CONFIG"

# Reserve extra space and inodes in /product partition for GApps (e.g. NikGapps)
BOARD_PRODUCTIMAGE_PARTITION_RESERVED_SIZE := 367001600
BOARD_PRODUCTIMAGE_EXTFS_INODE_COUNT := 8192
EOF
    echo "    [OK] Added reserved space & inodes for /product in BoardConfig.mk"
fi

