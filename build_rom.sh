#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# LineageOS 20 (Android 13) Build Script for Xiaomi Redmi 9A (dandelion/blossom)
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

LINEAGE_BRANCH="lineage-20.0"
WORK_DIR="${WORK_DIR:-$HOME/android/lineage-20}"
BUILD_TYPE="${BUILD_TYPE:-userdebug}"
JOBS="${JOBS:-$(nproc)}"
SYNC_JOBS="${SYNC_JOBS:-8}"
CCACHE_SIZE="${CCACHE_SIZE:-50G}"
SHALLOW_CLONE="${SHALLOW_CLONE:-1}"
APPLY_TWEAKS="${APPLY_TWEAKS:-1}"
SKIP_DEPS="${SKIP_DEPS:-0}"
SKIP_SYNC="${SKIP_SYNC:-0}"
CLEAN_OUT="${CLEAN_OUT:-0}"

MANIFEST_FILE="${SCRIPT_DIR}/local_manifests/lineage-20.xml"
TWEAKS_SCRIPT="${SCRIPT_DIR}/tweaks/apply_dandelion_tweaks.sh"

usage() {
    cat <<EOF
Usage: $0 [options]

Options:
  -w, --workdir <path>        Build directory. Default: \$HOME/android/lineage-20
  -t, --build-type <type>     userdebug | user | eng. Default: userdebug
  -j, --jobs <N>              Parallel compile jobs. Default: \$(nproc)
      --sync-jobs <N>         Parallel repo sync jobs. Default: 8
      --full-history          Disable shallow clone (--depth=1) on repo init
      --no-tweaks             Skip dandelion lightweight tweaks (build stock device tree)
      --skip-deps             Skip apt package & repo tool installation
      --skip-sync             Skip repo init & repo sync (rebuild existing tree)
      --clean                 Run 'mka installclean' before building
  -h, --help                  Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -w|--workdir)     WORK_DIR="$2"; shift 2 ;;
        -t|--build-type)  BUILD_TYPE="$2"; shift 2 ;;
        -j|--jobs)        JOBS="$2"; shift 2 ;;
        --sync-jobs)      SYNC_JOBS="$2"; shift 2 ;;
        --full-history)   SHALLOW_CLONE=0; shift ;;
        --no-tweaks)      APPLY_TWEAKS=0; shift ;;
        --skip-deps)      SKIP_DEPS=1; shift ;;
        --skip-sync)      SKIP_SYNC=1; shift ;;
        --clean)          CLEAN_OUT=1; shift ;;
        -h|--help)        usage; exit 0 ;;
        *) echo "Unknown option: $1"; usage; exit 1 ;;
    esac
done

if [[ ! -f "$MANIFEST_FILE" ]]; then
    echo "[ERROR] Local manifest not found: $MANIFEST_FILE"
    exit 1
fi

log() {
    echo ""
    echo "==> $*"
}

check_environment() {
    log "Checking host environment"
    if [[ "$(uname -s)" != "Linux" || "$(uname -m)" != "x86_64" ]]; then
        echo "[ERROR] Android ROM builds require Linux x86_64. Detected: $(uname -s) $(uname -m)"
        exit 1
    fi

    local mem_kb swap_kb total_gb free_gb
    mem_kb=$(awk '/MemTotal/ {print $2}' /proc/meminfo)
    swap_kb=$(awk '/SwapTotal/ {print $2}' /proc/meminfo)
    total_gb=$(( (mem_kb + swap_kb) / 1024 / 1024 ))
    mkdir -p "$WORK_DIR"
    free_gb=$(df -BG --output=avail "$WORK_DIR" | tail -n1 | tr -dc '0-9')

    echo "    Target ROM      : LineageOS 20 (${LINEAGE_BRANCH}) for blossom/dandelion (${BUILD_TYPE})"
    echo "    Work directory  : ${WORK_DIR}"
    echo "    Lightweight mod : $([[ "$APPLY_TWEAKS" == "1" ]] && echo "enabled" || echo "disabled")"
    echo "    RAM + Swap      : ${total_gb} GB"
    echo "    Free disk space : ${free_gb} GB"

    if (( total_gb < 16 )); then
        echo "[WARN] Total RAM + Swap is ${total_gb} GB (< 16 GB). Soong/Java builds may fail with OOM."
        echo "       Consider adding a swapfile (16-32 GB) or lowering --jobs (e.g., --jobs 4)."
    fi
    if (( free_gb < 250 )); then
        echo "[WARN] Free disk space is ${free_gb} GB (< 250 GB recommended). Build may run out of space."
    fi
}

install_dependencies() {
    log "Installing system build dependencies (Debian/Ubuntu)"
    if ! command -v apt-get &>/dev/null; then
        echo "[ERROR] apt-get not found. Install LineageOS build dependencies manually and re-run with --skip-deps."
        exit 1
    fi

    local sudo_cmd=""
    if [[ $EUID -ne 0 ]]; then
        sudo_cmd="sudo"
    fi

    $sudo_cmd apt-get update
    $sudo_cmd apt-get install -y \
        bc bison build-essential ccache curl flex g++-multilib gcc-multilib \
        git git-lfs gnupg gperf imagemagick libc6-dev-i386 libelf-dev \
        libgl1-mesa-dev libssl-dev libx11-dev libxml2 libxml2-utils \
        lzop pngcrush protobuf-compiler python3 python3-protobuf rsync \
        schedtool squashfs-tools x11proto-core-dev xsltproc zip zlib1g-dev

    # Packages whose names vary across Ubuntu 20.04 / 22.04 / 24.04
    local optional_pkgs=(
        lib32ncurses5-dev lib32readline-dev lib32z1-dev
        libncurses5 libncurses5-dev libncurses6 libncurses-dev libtinfo5
        python-is-python3
    )
    local install_optional=()
    for pkg in "${optional_pkgs[@]}"; do
        if apt-cache show "$pkg" &>/dev/null; then
            install_optional+=("$pkg")
        fi
    done
    if (( ${#install_optional[@]} > 0 )); then
        $sudo_cmd apt-get install -y "${install_optional[@]}"
    fi

    # Install repo tool
    mkdir -p "$HOME/bin"
    if [[ ":$PATH:" != *":$HOME/bin:"* ]]; then
        export PATH="$HOME/bin:$PATH"
    fi
    if ! command -v repo &>/dev/null; then
        log "Installing Google repo tool into $HOME/bin/repo"
        curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o "$HOME/bin/repo"
        chmod a+x "$HOME/bin/repo"
    fi

    git lfs install --skip-repo || true
}

ensure_git_identity() {
    if ! git config --global user.name &>/dev/null; then
        git config --global user.name "ROM Builder"
    fi
    if ! git config --global user.email &>/dev/null; then
        git config --global user.email "builder@localhost"
    fi
}

sync_sources() {
    cd "$WORK_DIR"
    ensure_git_identity

    if [[ -d ".repo/local_manifests" ]]; then
        rm -rf .repo/local_manifests
    fi

    local init_args=(-u https://github.com/LineageOS/android.git -b "$LINEAGE_BRANCH" --git-lfs)
    if [[ "$SHALLOW_CLONE" == "1" ]]; then
        init_args+=(--depth=1)
    fi

    log "Initializing LineageOS 20 repo (${LINEAGE_BRANCH})"
    repo init "${init_args[@]}"

    log "Installing local manifest for blossom/dandelion (LineageOS 20)"
    mkdir -p .repo/local_manifests
    cp "$MANIFEST_FILE" .repo/local_manifests/blossom.xml

    log "Syncing sources with -j${SYNC_JOBS} (this downloads ~100-150 GB and takes a while)"
    repo sync -c --no-clone-bundle --no-tags -j"$SYNC_JOBS"
}

apply_tweaks() {
    if [[ "$APPLY_TWEAKS" == "1" && -f "$TWEAKS_SCRIPT" ]]; then
        chmod +x "$TWEAKS_SCRIPT"
        "$TWEAKS_SCRIPT" "$WORK_DIR"
    elif [[ "$APPLY_TWEAKS" == "0" ]]; then
        log "Skipping lightweight tweaks (--no-tweaks); restoring stock device tree"
        if [[ -d "$WORK_DIR/device/xiaomi/blossom" ]]; then
            git -C "$WORK_DIR/device/xiaomi/blossom" checkout -- .
        fi
    fi
}

setup_ccache() {
    if command -v ccache &>/dev/null; then
        export USE_CCACHE=1
        export CCACHE_EXEC="$(command -v ccache)"
        export CCACHE_DIR="${CCACHE_DIR:-$HOME/.ccache}"
        ccache -M "$CCACHE_SIZE" >/dev/null
        log "ccache enabled (${CCACHE_SIZE} at ${CCACHE_DIR})"
    fi
}

build_rom() {
    cd "$WORK_DIR"
    setup_ccache

    export BUILD_USERNAME="${BUILD_USERNAME:-builder}"
    export BUILD_HOSTNAME="${BUILD_HOSTNAME:-buildbox}"

    log "Setting up LineageOS 20 build environment & running breakfast"
    set +u
    # shellcheck disable=SC1091
    source build/envsetup.sh

    breakfast blossom "$BUILD_TYPE" || lunch "lineage_blossom-${BUILD_TYPE}"

    if [[ "$CLEAN_OUT" == "1" ]]; then
        log "Cleaning previous output (installclean)"
        mka installclean
    fi

    log "Starting ROM compilation (mka bacon -j${JOBS})"
    mka bacon -j"$JOBS"
    set -u

    log "Build completed! Output files:"
    ls -lh "$WORK_DIR"/out/target/product/blossom/lineage-*.zip "$WORK_DIR"/out/target/product/blossom/boot.img "$WORK_DIR"/out/target/product/blossom/recovery.img 2>/dev/null || \
        ls -lh "$WORK_DIR"/out/target/product/blossom/

    local web_dir="/var/www/html/eiarf"
    if [[ -d "$web_dir" && -w "$web_dir" ]]; then
        log "Publishing build artifacts to web server ($web_dir)"
        cp -v "$WORK_DIR"/out/target/product/blossom/lineage-*.zip "$web_dir/" 2>/dev/null || true
        cp -v "$WORK_DIR"/out/target/product/blossom/boot.img "$web_dir/" 2>/dev/null || true
        cp -v "$WORK_DIR"/out/target/product/blossom/recovery.img "$web_dir/" 2>/dev/null || true
        echo "==> Download URL: https://ferrari.serverhive.in/eiarf/"
    fi
}

main() {
    check_environment

    if [[ "$SKIP_DEPS" != "1" ]]; then
        install_dependencies
    else
        export PATH="$HOME/bin:$PATH"
    fi

    if [[ "$SKIP_SYNC" != "1" ]]; then
        sync_sources
    fi

    apply_tweaks
    build_rom
}

main "$@"
