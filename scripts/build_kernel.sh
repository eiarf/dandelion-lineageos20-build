#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Standalone Kernel Build & Staging Script (Linux 4.19.325 — blossom / dandelion)
# Complies with Guideline Rules 3 & 4 (Single-Module Build & Sync-Before-Build Gate)
# Uses verified AOSP Android 13 prebuilt Clang + GCC 4.9 aarch64/arm binutils
# (required by arch/arm64/kernel/vdso32/Makefile CROSS_COMPILE_COMPAT)
# ==============================================================================

TOP="${1:-/serverhive5/eiarf/dumbos-13}"
KSRC="$TOP/kernel/xiaomi/blossom"
KOUT="$TOP/out/kernel_blossom"
KSTAGE="$TOP/device/xiaomi/blossom-kernel"
JOBS="${JOBS:-$(nproc)}"

if [[ ! -d "$KSRC" ]]; then
    echo "[ERROR] Kernel source not found: $KSRC"
    exit 1
fi

# Auto-detect verified AOSP prebuilt toolchains
CLANG_DIR="$(find "$TOP/prebuilts/clang/host/linux-x86" -maxdepth 1 -type d -name 'clang-r*' | sort -V | tail -n1)"
GCC64_BIN="$TOP/prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9/bin"
GCC32_BIN="$TOP/prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.9/bin"

if [[ -z "$CLANG_DIR" || ! -x "$CLANG_DIR/bin/clang" ]]; then
    echo "[ERROR] AOSP Clang not found under $TOP/prebuilts/clang/host/linux-x86"
    exit 1
fi
if [[ ! -x "$GCC64_BIN/aarch64-linux-android-as" ]]; then
    echo "[ERROR] Missing AOSP 64-bit GCC binutils at $GCC64_BIN"
    exit 1
fi
if [[ ! -x "$GCC32_BIN/arm-linux-androideabi-elfedit" ]]; then
    echo "[ERROR] Missing AOSP 32-bit GCC binutils (needed by vdso32) at $GCC32_BIN"
    exit 1
fi

export PATH="$CLANG_DIR/bin:$GCC64_BIN:$GCC32_BIN:$PATH"
export LD_LIBRARY_PATH="$CLANG_DIR/lib64:${LD_LIBRARY_PATH:-}"
export ARCH=arm64
export SUBARCH=arm64
export KBUILD_BUILD_USER="dumbos"
export KBUILD_BUILD_HOST="serverhive"

MAKE_ARGS=(
    O="$KOUT"
    ARCH=arm64
    CC=clang
    LD=ld.lld
    AR=llvm-ar
    NM=llvm-nm
    OBJCOPY=llvm-objcopy
    OBJDUMP=llvm-objdump
    READELF=llvm-readelf
    STRIP=llvm-strip
    LLVM=1
    LLVM_IAS=1
    CLANG_TRIPLE=aarch64-linux-gnu-
    CROSS_COMPILE=aarch64-linux-android-
    CROSS_COMPILE_COMPAT=arm-linux-androideabi-
)

echo "==> Building kernel/xiaomi/blossom using:"
echo "    Clang : $CLANG_DIR"
echo "    GCC64 : $GCC64_BIN"
echo "    GCC32 : $GCC32_BIN"
mkdir -p "$KOUT"

make -C "$KSRC" "${MAKE_ARGS[@]}" blossom_defconfig

# Verify critical built-in flags (Rule 4 Parity Check + SELinux Enforcing + zRAM LZ4)
echo "==> Verifying critical kernel config flags"
for flag in \
    "CONFIG_SECURITY_SELINUX=y" \
    "CONFIG_MTK_PTPOD=y" \
    "CONFIG_MTK_CPU_FREQ=y" \
    "CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y" \
    "CONFIG_CPU_FREQ_GOV_CONSERVATIVE=y" \
    "CONFIG_CPU_FREQ_GOV_POWERSAVE=y" \
    "CONFIG_ZRAM=y" \
    "CONFIG_CRYPTO_LZ4=y" \
    "CONFIG_PSTORE_RAM=y" \
    "CONFIG_WLAN_DRV_BUILD_IN=y" \
    "CONFIG_MTK_COMBO_BT=y" \
    "CONFIG_MTK_COMBO_GPS=y" \
    "CONFIG_MTK_FMRADIO=y" \
    "CONFIG_MTK_FPSGO_V3=y" \
    "CONFIG_SND_SOC_MT6357_ACCDET=y"
do
    if ! grep -qx "$flag" "$KOUT/.config"; then
        echo "[ERROR] Missing required kernel config flag: $flag"
        exit 1
    fi
done

if grep -qx "CONFIG_MODULES=y" "$KOUT/.config"; then
    echo "[WARN] CONFIG_MODULES=y is enabled; remember to check .ko module parity!"
fi

echo "==> Compiling Image.gz and DTBs (-j${JOBS})"
make -C "$KSRC" "${MAKE_ARGS[@]}" -j"$JOBS" Image.gz dtbs

IMAGE_GZ="$KOUT/arch/arm64/boot/Image.gz"
DTB_MT6765="$KOUT/arch/arm64/boot/dts/mediatek/mt6765.dtb"

test -f "$IMAGE_GZ"
test -f "$DTB_MT6765"

# Verify ramoops reserved-memory node is embedded in compiled DTB
if ! strings "$DTB_MT6765" | grep -x "ramoops" >/dev/null; then
    echo "[ERROR] Compiled mt6765.dtb is missing ramoops node!"
    exit 1
fi
echo "    [OK] Verified ramoops node present in mt6765.dtb"

echo "==> Staging freshly compiled kernel & DTB into $KSTAGE"
cp -v "$IMAGE_GZ" "$KSTAGE/kernel"
cp -v "$DTB_MT6765" "$KSTAGE/dtb.img"

echo "==> Kernel build artifacts:"
ls -lh "$KSTAGE/kernel" "$KSTAGE/dtb.img" "$KSTAGE/dtbo.img"
sha256sum "$KSTAGE/kernel" "$KSTAGE/dtb.img" "$KSTAGE/dtbo.img"
