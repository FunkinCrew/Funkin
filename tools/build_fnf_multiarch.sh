#!/usr/bin/env bash
# ==============================================================================
# Friday Night Funkin' (V-Slice) Multi-Architecture Compiling Script - Made by Miiyamoto255
# UI: Whiptail (default) or CLI (--cli)
# Targets:
#   1) Linux ARM64 (aarch64)  -> .deb
#   2) Linux ARM32 (armhf)    -> .deb
#   3) Android ARMv7          -> .apk
#   4) Windows ARM64          -> .exe
#
# Uses QEMU (qemu-user-static / qemu-system-aarch64) automatically when the
# host CPU is not ARM for Linux ARM and Windows ARM targets.
# Uses shallow git clones (--depth 1) to minimize bandwidth usage.
# ==============================================================================

set -euo pipefail

# ------------------------------------------------------------------------------
# Configuration & Defaults
# ------------------------------------------------------------------------------
BACKTITLE="Friday Night Funkin' V-Slice — Multi-Arch Compiler (Whiptail)"
REPO_URL="https://github.com/FunkinCrew/Funkin.git"
HAXE_VERSION="4.3.6"
NEKO_VERSION="2.3.0"
LLVM_MINGW_VERSION="20241217"

DEFAULT_SRC_DIR="$HOME/Funkin"
DEFAULT_OUT_DIR="$HOME/fnf-vslice-builds"
LOG_FILE="/tmp/fnf_vslice_build_$(date +%Y%m%d_%H%M%S).log"

HOST_ARCH="$(uname -m)"
USE_CLI=false
AUTO_YES=false
TARGET_ARCH=""
FUNKIN_VERSION=""
SRC_DIR=""
OUT_DIR=""
BUILD_MODE="-release"
EXTRA_DEFINES=()
DEFINES_SET=false
WIN_ARM_METHOD="llvm-mingw"
WIN_QCOW2_PATH=""
CHROOT_ROOTFS_DIR=""

# ------------------------------------------------------------------------------
# Usage & Argument Parsing
# ------------------------------------------------------------------------------
print_usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --cli                     Run in terminal CLI mode instead of Whiptail UI
  -t, --target <target>     Target: linux-arm64 | linux-arm32 | android-armv7 | windows-arm64
  -v, --version <ref>       Branch, tag, or commit (e.g. main, v0.8.1)
  -s, --src <dir>           Source directory (default: $DEFAULT_SRC_DIR)
  -o, --out <dir>           Output directory (default: $DEFAULT_OUT_DIR)
  --debug                   Build in -debug mode instead of -release
  --clean                   Pass -clean to lime rebuild/build
  --no-default-defines      Do not add default -DGITHUB_BUILD/-DFEATURE_* defines
  -D <flag>                 Add an extra Haxe/Lime define (e.g. -DNO_FEATURE_DISCORD_RPC)
  --win-method <method>     Windows ARM64 method: llvm-mingw | qemu-vm
  --qcow2 <path>            Path to Windows ARM64 .qcow2 image (for --win-method qemu-vm)
  -y, --yes                 Skip confirmation prompt in --cli mode
  -h, --help                Show this help message and exit

Examples:
  $(basename "$0")
  $(basename "$0") --cli
  $(basename "$0") --cli -t linux-arm64 -v v0.8.1 -y
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --cli)
                USE_CLI=true
                shift
                ;;
            -t|--target)
                [[ $# -ge 2 ]] || { echo "Missing value for $1" >&2; exit 1; }
                TARGET_ARCH="$2"
                shift 2
                ;;
            -v|--version)
                [[ $# -ge 2 ]] || { echo "Missing value for $1" >&2; exit 1; }
                FUNKIN_VERSION="$2"
                shift 2
                ;;
            -s|--src)
                [[ $# -ge 2 ]] || { echo "Missing value for $1" >&2; exit 1; }
                SRC_DIR="$2"
                shift 2
                ;;
            -o|--out)
                [[ $# -ge 2 ]] || { echo "Missing value for $1" >&2; exit 1; }
                OUT_DIR="$2"
                shift 2
                ;;
            --debug)
                BUILD_MODE="-debug"
                shift
                ;;
            --clean)
                EXTRA_DEFINES+=("-clean")
                shift
                ;;
            --no-default-defines)
                DEFINES_SET=true
                shift
                ;;
            -D)
                [[ $# -ge 2 ]] || { echo "Missing value for -D" >&2; exit 1; }
                EXTRA_DEFINES+=("-D$2")
                DEFINES_SET=true
                shift 2
                ;;
            -D*)
                EXTRA_DEFINES+=("$1")
                DEFINES_SET=true
                shift
                ;;
            --win-method)
                [[ $# -ge 2 ]] || { echo "Missing value for $1" >&2; exit 1; }
                WIN_ARM_METHOD="$2"
                shift 2
                ;;
            --qcow2)
                [[ $# -ge 2 ]] || { echo "Missing value for $1" >&2; exit 1; }
                WIN_QCOW2_PATH="$2"
                shift 2
                ;;
            -y|--yes)
                AUTO_YES=true
                shift
                ;;
            -h|--help)
                print_usage
                exit 0
                ;;
            *)
                echo "Unknown option: $1" >&2
                print_usage >&2
                exit 1
                ;;
        esac
    done
}

# ------------------------------------------------------------------------------
# Logging & UI Helpers
# ------------------------------------------------------------------------------
log() {
    echo "[$(date '+%H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

die() {
    log "ERROR: $*"
    if [[ "$USE_CLI" == false ]] && command -v whiptail >/dev/null 2>&1; then
        whiptail --title "Build Failed" --backtitle "$BACKTITLE" \
            --msgbox "Error: $*\n\nCheck log for details:\n$LOG_FILE" 12 72
    else
        echo "Build failed. Check log: $LOG_FILE" >&2
    fi
    exit 1
}

ensure_whiptail() {
    [[ "$USE_CLI" == true ]] && return 0
    if command -v whiptail >/dev/null 2>&1; then
        return 0
    fi
    echo "whiptail not found. Installing..."
    if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update && sudo apt-get install -y whiptail
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y newt
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -Sy --noconfirm libnewt
    else
        echo "Please install 'whiptail' (newt) or run with --cli."
        exit 1
    fi
}

is_host_arm64() {
    [[ "$HOST_ARCH" == "aarch64" || "$HOST_ARCH" == "arm64" ]]
}

is_host_arm32() {
    [[ "$HOST_ARCH" == "armv7l" || "$HOST_ARCH" == "armv7" || "$HOST_ARCH" == "armhf" ]]
}

normalize_path() {
    local p="$1"
    local fallback="$2"
    p="${p#"${p%%[![:space:]]*}"}"
    p="${p%"${p##*[![:space:]]}"}"
    if [[ -z "$p" ]]; then
        p="$fallback"
    fi
    p="${p/#\~/$HOME}"
    echo "$p"
}

fetch_available_tags() {
    if command -v git >/dev/null 2>&1; then
        git ls-remote --tags --refs --sort=-v:refname "$REPO_URL" 2>/dev/null \
            | awk -F'refs/tags/' '{print $2}' | head -n 12 || true
    fi
}

version_ge() {
    # Returns 0 if $1 >= $2 (semver)
    [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n 1)" == "$2" ]]
}

# ------------------------------------------------------------------------------
# Whiptail UI
# ------------------------------------------------------------------------------
select_funkin_version_whiptail() {
    local menu_items=("main" "Latest development branch (main)")
    log "Fetching available FNF V-Slice tags from GitHub..."
    local tags
    tags="$(fetch_available_tags)"
    if [[ -n "$tags" ]]; then
        while IFS= read -r tag; do
            [[ -z "$tag" ]] && continue
            menu_items+=("$tag" "Release tag $tag")
        done <<< "$tags"
    else
        menu_items+=(
            "v0.8.1" "Release v0.8.1"
            "v0.8.0" "Release v0.8.0"
            "v0.7.1" "Release v0.7.1"
            "v0.6.3" "Release v0.6.3"
        )
    fi
    menu_items+=("custom" "Enter a custom branch, tag, or commit")

    local chosen
    chosen=$(whiptail --title "Select FNF V-Slice Version" --backtitle "$BACKTITLE" \
        --menu "Choose which branch or release tag to clone (--depth 1):" 20 72 10 \
        "${menu_items[@]}" \
        3>&1 1>&2 2>&3) || exit 0

    if [[ "$chosen" == "custom" ]]; then
        chosen=$(whiptail --title "Custom Version" --backtitle "$BACKTITLE" \
            --inputbox "Enter branch name, tag (e.g. v0.8.1), or commit hash:" \
            10 72 "main" 3>&1 1>&2 2>&3) || exit 0
        chosen="$(normalize_path "$chosen" "main")"
    fi

    FUNKIN_VERSION="${chosen:-main}"
}

show_whiptail_ui() {
    TARGET_ARCH=$(whiptail --title "Select Target Platform" --backtitle "$BACKTITLE" \
        --menu "Host CPU detected: $HOST_ARCH\nChoose the FNF V-Slice build target:" 16 72 4 \
        "linux-arm64"   "Linux ARM64 (aarch64)  -> .deb package" \
        "linux-arm32"   "Linux ARM32 (armhf)    -> .deb package" \
        "android-armv7" "Android ARMv7          -> .apk package" \
        "windows-arm64" "Windows ARM64          -> .exe package" \
        3>&1 1>&2 2>&3) || exit 0

    select_funkin_version_whiptail

    local raw_src=""
    raw_src=$(whiptail --title "Source Directory" --backtitle "$BACKTITLE" \
        --inputbox "Enter path to FunkinCrew/Funkin source directory\n(will be shallow-cloned with --depth 1 if it does not exist):" \
        11 72 "$DEFAULT_SRC_DIR" 3>&1 1>&2 2>&3) || exit 0
    SRC_DIR="$(normalize_path "$raw_src" "$DEFAULT_SRC_DIR")"

    local raw_out=""
    raw_out=$(whiptail --title "Output Directory" --backtitle "$BACKTITLE" \
        --inputbox "Enter output directory for the final .deb / .apk / .exe:" \
        10 72 "$DEFAULT_OUT_DIR" 3>&1 1>&2 2>&3) || exit 0
    OUT_DIR="$(normalize_path "$raw_out" "$DEFAULT_OUT_DIR")"

    local flags_raw=""
    flags_raw=$(whiptail --title "Build Options & Feature Flags" --backtitle "$BACKTITLE" \
        --checklist "Select optional Haxe/Lime defines (Space to toggle, Enter to confirm):" 17 76 6 \
        "DEBUG"             "Build in -debug mode instead of -release" OFF \
        "GITHUB_BUILD"      "Enable -DGITHUB_BUILD (debug hotkeys without -debug)" ON \
        "POLYMOD_MODS"      "Enable -DFEATURE_POLYMOD_MODS (modding support)" ON \
        "VIDEO_PLAYBACK"    "Enable -DFEATURE_VIDEO_PLAYBACK (hxvlc cutscenes)" ON \
        "NO_DISCORD_RPC"    "Disable Discord RPC (-DNO_FEATURE_DISCORD_RPC)" ON \
        "CLEAN_BUILD"       "Pass -clean to lime rebuild/build" OFF \
        3>&1 1>&2 2>&3) || exit 0

    for flag in $flags_raw; do
        flag="${flag//\"/}"
        case "$flag" in
            DEBUG)          BUILD_MODE="-debug" ;;
            GITHUB_BUILD)   EXTRA_DEFINES+=("-DGITHUB_BUILD") ;;
            POLYMOD_MODS)   EXTRA_DEFINES+=("-DFEATURE_POLYMOD_MODS") ;;
            VIDEO_PLAYBACK) EXTRA_DEFINES+=("-DFEATURE_VIDEO_PLAYBACK") ;;
            NO_DISCORD_RPC) EXTRA_DEFINES+=("-DNO_FEATURE_DISCORD_RPC") ;;
            CLEAN_BUILD)    EXTRA_DEFINES+=("-clean") ;;
        esac
    done

    if [[ "$TARGET_ARCH" == "windows-arm64" ]]; then
        WIN_ARM_METHOD=$(whiptail --title "Windows ARM64 Toolchain" --backtitle "$BACKTITLE" \
            --menu "Choose how to compile Windows ARM64 (.exe) on Linux:" 14 74 2 \
            "llvm-mingw" "Cross-compile on Linux using llvm-mingw (aarch64-w64-mingw32)" \
            "qemu-vm"    "Use QEMU (qemu-system-aarch64) with a Windows ARM64 QCOW2 image" \
            3>&1 1>&2 2>&3) || exit 0

        if [[ "$WIN_ARM_METHOD" == "qemu-vm" ]]; then
            local raw_qcow2=""
            raw_qcow2=$(whiptail --title "Windows ARM64 QCOW2 Image" --backtitle "$BACKTITLE" \
                --inputbox "Path to your Windows 11 ARM64 QEMU disk image (.qcow2):" \
                10 72 "$HOME/vms/win11-arm64.qcow2" 3>&1 1>&2 2>&3) || exit 0
            WIN_QCOW2_PATH="$(normalize_path "$raw_qcow2" "$HOME/vms/win11-arm64.qcow2")"
        fi
    fi

    whiptail --title "Confirm Build" --backtitle "$BACKTITLE" \
        --yesno "Target:       $TARGET_ARCH\nVersion:      $FUNKIN_VERSION (--depth 1)\nHost CPU:     $HOST_ARCH\nSource Dir:   $SRC_DIR\nOutput Dir:   $OUT_DIR\nBuild Mode:   $BUILD_MODE\nFlags:        ${EXTRA_DEFINES[*]:-none}\n\nProceed with dependency installation and compilation?" \
        16 74 || exit 0
}

# ------------------------------------------------------------------------------
# CLI Interactive / Flag-Driven Setup
# ------------------------------------------------------------------------------
show_cli_ui() {
    echo "=== Friday Night Funkin' V-Slice Multi-Arch Builder (CLI Mode) ==="
    echo "Host CPU: $HOST_ARCH"
    echo

    if [[ -z "$TARGET_ARCH" ]]; then
        echo "Select target platform:"
        echo "  1) linux-arm64   (Linux ARM64 -> .deb)"
        echo "  2) linux-arm32   (Linux ARM32 -> .deb)"
        echo "  3) android-armv7 (Android ARMv7 -> .apk)"
        echo "  4) windows-arm64 (Windows ARM64 -> .exe)"
        local choice=""
        read -rp "Enter choice [1-4]: " choice
        case "$choice" in
            1|linux-arm64)   TARGET_ARCH="linux-arm64" ;;
            2|linux-arm32)   TARGET_ARCH="linux-arm32" ;;
            3|android-armv7) TARGET_ARCH="android-armv7" ;;
            4|windows-arm64) TARGET_ARCH="windows-arm64" ;;
            *) die "Invalid target selection: $choice" ;;
        esac
    fi

    if [[ -z "$FUNKIN_VERSION" ]]; then
        echo
        echo "Fetching available FNF V-Slice tags from GitHub..."
        local tags
        tags="$(fetch_available_tags)"
        if [[ -n "$tags" ]]; then
            echo "Recent tags:"
            echo "$tags" | sed 's/^/  - /'
        fi
        local ver_input=""
        read -rp "Enter branch/tag/commit [default: main]: " ver_input
        FUNKIN_VERSION="$(normalize_path "$ver_input" "main")"
    fi

    if [[ -z "$SRC_DIR" ]]; then
        local src_input=""
        read -rp "Source directory [default: $DEFAULT_SRC_DIR]: " src_input
        SRC_DIR="$(normalize_path "$src_input" "$DEFAULT_SRC_DIR")"
    else
        SRC_DIR="$(normalize_path "$SRC_DIR" "$DEFAULT_SRC_DIR")"
    fi

    if [[ -z "$OUT_DIR" ]]; then
        local out_input=""
        read -rp "Output directory [default: $DEFAULT_OUT_DIR]: " out_input
        OUT_DIR="$(normalize_path "$out_input" "$DEFAULT_OUT_DIR")"
    else
        OUT_DIR="$(normalize_path "$OUT_DIR" "$DEFAULT_OUT_DIR")"
    fi

    if [[ "$DEFINES_SET" == false ]]; then
        EXTRA_DEFINES+=(
            "-DGITHUB_BUILD"
            "-DFEATURE_POLYMOD_MODS"
            "-DFEATURE_VIDEO_PLAYBACK"
            "-DNO_FEATURE_DISCORD_RPC"
        )
    fi

    if [[ "$TARGET_ARCH" == "windows-arm64" && "$WIN_ARM_METHOD" == "qemu-vm" && -z "$WIN_QCOW2_PATH" ]]; then
        local qcow_input=""
        read -rp "Path to Windows 11 ARM64 QCOW2 image [default: $HOME/vms/win11-arm64.qcow2]: " qcow_input
        WIN_QCOW2_PATH="$(normalize_path "$qcow_input" "$HOME/vms/win11-arm64.qcow2")"
    fi

    echo
    echo "Build Configuration:"
    echo "  Target:     $TARGET_ARCH"
    echo "  Version:    $FUNKIN_VERSION (--depth 1)"
    echo "  Source Dir: $SRC_DIR"
    echo "  Output Dir: $OUT_DIR"
    echo "  Mode:       $BUILD_MODE"
    echo "  Flags:      ${EXTRA_DEFINES[*]:-none}"
    if [[ "$TARGET_ARCH" == "windows-arm64" ]]; then
        echo "  Win Method: $WIN_ARM_METHOD"
    fi
    echo

    if [[ "$AUTO_YES" == false ]]; then
        local confirm=""
        read -rp "Proceed with dependency installation and compilation? [Y/n]: " confirm
        case "${confirm:-Y}" in
            [yY]|[yY][eE][sS]) ;;
            *) echo "Aborted."; exit 0 ;;
        esac
    fi
}

# ------------------------------------------------------------------------------
# Base System Dependencies, Haxe, Neko, & Funkin Source
# ------------------------------------------------------------------------------
needs_qemu_chroot() {
    case "$TARGET_ARCH" in
        linux-arm64) ! is_host_arm64 ;;
        linux-arm32) ! is_host_arm32 ;;
        *) return 1 ;;
    esac
}

install_host_minimal_packages() {
    log "Installing minimal host dependencies (git, dpkg-dev)..."
    if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update
        sudo apt-get install -y git curl wget dpkg-dev
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y git curl wget dpkg
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -Sy --needed --noconfirm git curl wget dpkg
    fi
}

install_base_packages() {
    log "Installing base build dependencies..."
    if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update
        sudo apt-get install -y \
            git curl wget unzip xz-utils tar build-essential python3 \
            g++ gcc make cmake pkg-config dpkg-dev \
            libgl1-mesa-dev libglu1-mesa-dev libasound2-dev \
            libx11-dev libxext-dev libxi-dev libxrandr-dev libxinerama-dev libxss-dev libxfixes-dev libxtst-dev libxkbcommon-dev \
            libpulse-dev libxcursor-dev libdbus-1-dev libdrm-dev libgbm-dev \
            libudev-dev libwayland-dev libpipewire-0.3-dev libvlc-dev libvlccore-dev
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y \
            git curl wget unzip xz tar gcc gcc-c++ make cmake pkgconf-pkg-config python3 \
            mesa-libGL-devel mesa-libGLU-devel alsa-lib-devel \
            libX11-devel libXext-devel libXi-devel libXrandr-devel libXinerama-devel libXScrnSaver-devel libXfixes-devel libXtst-devel libxkbcommon-devel \
            pulseaudio-libs-devel libXcursor-devel dbus-devel libdrm-devel \
            systemd-devel wayland-devel pipewire-devel vlc-devel dpkg
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -Sy --needed --noconfirm \
            git curl wget unzip xz tar base-devel cmake pkgconf python \
            mesa glu alsa-lib libx11 libxext libxi libxrandr libxinerama libxss libxfixes libxtst libxkbcommon \
            libpulse libxcursor dbus libdrm systemd wayland pipewire vlc dpkg
    else
        die "Unsupported package manager. Please use Debian/Ubuntu, Fedora, or Arch Linux."
    fi
}

install_haxe_and_neko() {
    local current_haxe=""
    if command -v haxe >/dev/null 2>&1; then
        current_haxe="$(haxe --version 2>/dev/null | head -n1 || true)"
    fi

    if [[ -d "/opt/haxe/std" ]]; then
        export HAXE_STD_PATH="/opt/haxe/std"
    fi
    if [[ -n "$current_haxe" ]] && version_ge "$current_haxe" "$HAXE_VERSION" && command -v neko >/dev/null 2>&1; then
        log "Haxe $current_haxe (>= $HAXE_VERSION) and Neko already installed."
        return 0
    fi

    log "Installing Haxe (>= $HAXE_VERSION) and Neko..."

    # On ARM hosts, HaxeFoundation does not publish official Linux ARM tarballs; use distro package manager
    if is_host_arm64 || is_host_arm32; then
        if command -v apt-get >/dev/null 2>&1; then
            sudo apt-get update && sudo apt-get install -y haxe neko neko-dev
        elif command -v dnf >/dev/null 2>&1; then
            sudo dnf install -y haxe neko
        elif command -v pacman >/dev/null 2>&1; then
            sudo pacman -Sy --needed --noconfirm haxe neko
        fi
        current_haxe="$(haxe --version 2>/dev/null | head -n1 || true)"
        [[ -n "$current_haxe" ]] || die "Haxe installation failed on ARM host."
        mkdir -p "$HOME/haxelib"
        haxelib setup "$HOME/haxelib"
        log "Haxe $current_haxe ready."
        return 0
    fi

    # x86_64 Linux: download official Haxe 4.3.6 linux64 tarball + Neko
    local tmp_dir
    tmp_dir="$(mktemp -d)"

    if ! command -v neko >/dev/null 2>&1; then
        if command -v apt-get >/dev/null 2>&1; then
            sudo apt-get install -y neko neko-dev || true
        fi
        if ! command -v neko >/dev/null 2>&1; then
            wget -qO "$tmp_dir/neko.tar.gz" \
                "https://github.com/HaxeFoundation/neko/releases/download/v${NEKO_VERSION//./-}/neko-${NEKO_VERSION}-linux64.tar.gz" || true
            if [[ -s "$tmp_dir/neko.tar.gz" ]]; then
                sudo mkdir -p /opt/neko
                sudo tar -xzf "$tmp_dir/neko.tar.gz" -C /opt/neko --strip-components=1
                sudo ln -sf /opt/neko/neko /usr/local/bin/neko
                sudo ln -sf /opt/neko/nekoc /usr/local/bin/nekoc
                sudo ln -sf /opt/neko/libneko.so* /usr/local/lib/ || true
                sudo ldconfig
            fi
        fi
    fi

    local haxe_url="https://github.com/HaxeFoundation/haxe/releases/download/${HAXE_VERSION}/haxe-${HAXE_VERSION}-linux64.tar.gz"
    wget -qO "$tmp_dir/haxe.tar.gz" "$haxe_url" \
        || die "Failed to download Haxe $HAXE_VERSION from $haxe_url"
    sudo mkdir -p /opt/haxe
    sudo tar -xzf "$tmp_dir/haxe.tar.gz" -C /opt/haxe --strip-components=1
    sudo ln -sf /opt/haxe/haxe /usr/local/bin/haxe
    sudo ln -sf /opt/haxe/haxelib /usr/local/bin/haxelib
    sudo mkdir -p /usr/local/lib/haxe
    sudo ln -sfn /opt/haxe/std /usr/local/lib/haxe/std
    export HAXE_STD_PATH="/opt/haxe/std"

    rm -rf "$tmp_dir"
    mkdir -p "$HOME/haxelib"
    haxelib setup "$HOME/haxelib"
    log "Haxe $(haxe --version) ready."
}

prepare_funkin_source() {
    [[ -n "$SRC_DIR" ]] || die "Source directory path cannot be empty."
    [[ -n "$OUT_DIR" ]] || die "Output directory path cannot be empty."

    mkdir -p "$(dirname "$SRC_DIR")" "$OUT_DIR"

    if [[ ! -d "$SRC_DIR/.git" ]]; then
        log "Shallow-cloning FunkinCrew/Funkin ($FUNKIN_VERSION, --depth 1) into $SRC_DIR..."
        if ! git clone --depth 1 --branch "$FUNKIN_VERSION" "$REPO_URL" "$SRC_DIR"; then
            git clone --depth 1 "$REPO_URL" "$SRC_DIR"
            cd "$SRC_DIR"
            git fetch --depth 1 origin "$FUNKIN_VERSION"
            git checkout FETCH_HEAD
        fi
    else
        log "Using existing Funkin repository at $SRC_DIR; checking out $FUNKIN_VERSION (--depth 1)..."
        cd "$SRC_DIR"
        git fetch --depth 1 origin "$FUNKIN_VERSION" || git fetch --depth 1 origin "refs/tags/$FUNKIN_VERSION:refs/tags/$FUNKIN_VERSION" || true
        git checkout "$FUNKIN_VERSION" 2>/dev/null || git checkout FETCH_HEAD
    fi

    cd "$SRC_DIR"
    touch .env
    log "Updating git submodules (--depth 1, including funkin.assets)..."
    git submodule update --init --recursive --depth 1
}

# Pre-seed git libraries from hmm.json if hmm/haxelib shallow-checkout fails on a commit SHA
preseed_hmm_git_libs() {
    python3 - <<'PYEOF'
import json, os, subprocess

if not os.path.exists("hmm.json"):
    raise SystemExit(0)

with open("hmm.json") as f:
    data = json.load(f)

os.makedirs(".haxelib", exist_ok=True)
for dep in data.get("dependencies", []):
    if dep.get("type") != "git":
        continue
    name = dep["name"]
    url = dep["url"]
    ref = dep.get("ref") or dep.get("branch") or "HEAD"
    lib_dir = os.path.join(".haxelib", name.replace(".", ","))
    git_dir = os.path.join(lib_dir, "git")
    os.makedirs(lib_dir, exist_ok=True)
    if not os.path.exists(os.path.join(git_dir, ".git")):
        subprocess.run(["git", "clone", "--filter=blob:none", url, git_dir], check=True)
    else:
        subprocess.run(["git", "-C", git_dir, "fetch", "--all", "--tags"], check=False)
    res = subprocess.run(["git", "-C", git_dir, "checkout", ref], check=False)
    if res.returncode != 0:
        subprocess.run(["git", "-C", git_dir, "fetch", "--unshallow"], check=False)
        subprocess.run(["git", "-C", git_dir, "fetch", "origin", ref], check=False)
        subprocess.run(["git", "-C", git_dir, "checkout", ref], check=True)
    with open(os.path.join(lib_dir, ".current"), "w") as cf:
        cf.write("git")
PYEOF
}

patch_lime_openal_for_arm() {
    local openal_dir=".haxelib/lime/git/project/lib/openal"
    [[ -d "$openal_dir" ]] || return 0
    log "Patching Lime OpenAL headers for ARM (disabling x86 HAVE_CPUID_H / SSE)..."
    python3 - <<'PYINNER'
import os, re

arm_guard = '''
/* FNF_ARM_PATCHED */
#if defined(__aarch64__) || defined(__arm__)
#undef HAVE_CPUID_H
#undef HAVE_SSE
#undef HAVE_SSE2
#undef HAVE_SSE3
#undef HAVE_SSE4_1
#endif
'''

for base in (".haxelib/lime/git/project/lib/openal", os.path.expanduser("~/haxelib/lime")):
    if not os.path.isdir(base):
        continue
    for root, _, files in os.walk(base):
        for fn in files:
            if fn.endswith((".c", ".cpp", ".h", ".hpp")):
                p = os.path.join(root, fn)
                with open(p, "r", encoding="utf-8", errors="ignore") as f:
                    c = f.read()
                if "FNF_ARM_PATCHED" in c:
                    continue
                if re.search(r'#\s*include\s*[<"]cpuid\.h[>"]', c):
                    c = "/* FNF_ARM_PATCHED */\n" + re.sub(
                        r'(#\s*include\s*[<"]cpuid\.h[>"])',
                        r'#if defined(__x86_64__) || defined(__i386__)\n\1\n#endif',
                        c,
                    )
                    with open(p, "w", encoding="utf-8") as f:
                        f.write(c)
                elif fn.startswith("config") and fn.endswith(".h"):
                    with open(p, "w", encoding="utf-8") as f:
                        f.write(c + arm_guard)
PYINNER
}

setup_haxelibs_and_lime() {
    cd "$SRC_DIR"
    git config --global advice.detachedHead false || true
    log "Installing FunkinCrew patched haxelib/hmm and project dependencies..."
    haxelib --global git haxelib https://github.com/FunkinCrew/haxelib.git --quiet || true
    haxelib --global git hmm https://github.com/FunkinCrew/hmm.git --quiet || true
    haxelib --global install hmm --quiet || true
    haxelib --global run hmm setup --quiet || true

    if ! haxelib --global run hmm install -q; then
        log "hmm install hit a git checkout issue; pre-seeding git dependencies from hmm.json..."
        preseed_hmm_git_libs
        haxelib --global run hmm install -q
    fi

    haxelib --global fixrepo || true

    if [[ -d ".haxelib/hxcpp/git/tools/hxcpp" ]]; then
        log "Compiling hxcpp build tool..."
        pushd .haxelib/hxcpp/git/tools/hxcpp >/dev/null
        haxe compile.hxml
        popd >/dev/null
    fi

    if [[ -d ".haxelib/lime/git" ]]; then
        log "Ensuring Lime submodules are initialized (--depth 1)..."
        git -C .haxelib/lime/git submodule init || true
        git -C .haxelib/lime/git submodule sync || true
        git -C .haxelib/lime/git submodule update --init --recursive --depth 1 || true
    fi
    if is_host_arm64 || is_host_arm32; then
        patch_lime_openal_for_arm
    fi

    haxelib --always run lime setup -nocffi
    haxelib run lime rebuild tools -nocffi || true
    haxelib run lime rebuild hxcpp -nocffi || true
}

# ------------------------------------------------------------------------------
# Packaging Helpers
# ------------------------------------------------------------------------------
detect_deb_version() {
    local ver=""
    if [[ -f "$SRC_DIR/project.hxp" ]]; then
        ver=$(grep -oE 'VERSION[^"]*"[0-9]+[^"]*"' "$SRC_DIR/project.hxp" | head -n 1 | grep -oE '"[^"]+"' | tr -d '"' || true)
    fi
    if [[ -z "$ver" ]]; then
        ver="${FUNKIN_VERSION#v}"
    fi
    if [[ ! "$ver" =~ ^[0-9] ]]; then
        ver="0.0.0-${ver}"
    fi
    echo "$ver"
}

package_deb() {
    local bin_dir="$1"
    local deb_arch="$2" # arm64 or armhf
    local version
    version="$(detect_deb_version)"
    local pkg_name="fnf-vslice"
    local stage_dir
    stage_dir="$(mktemp -d)"

    log "Packaging $bin_dir into .deb ($deb_arch, version $version)..."
    mkdir -p "$stage_dir/DEBIAN" \
             "$stage_dir/opt/$pkg_name" \
             "$stage_dir/usr/local/bin" \
             "$stage_dir/usr/share/applications"

    cp -a "$bin_dir"/. "$stage_dir/opt/$pkg_name/"
    chmod +x "$stage_dir/opt/$pkg_name/Funkin" || true
    mkdir -p "$stage_dir/opt/$pkg_name/logs" "$stage_dir/opt/$pkg_name/mods"
    chmod 1777 "$stage_dir/opt/$pkg_name/logs" "$stage_dir/opt/$pkg_name/mods"

    cat > "$stage_dir/usr/local/bin/$pkg_name" <<'EOF'
#!/usr/bin/env bash
cd /opt/fnf-vslice || exit 1
exec ./Funkin "$@"
EOF
    chmod 0755 "$stage_dir/usr/local/bin/$pkg_name"

    cat > "$stage_dir/usr/share/applications/$pkg_name.desktop" <<EOF
[Desktop Entry]
Name=Friday Night Funkin' (V-Slice)
Comment=Rhythm game built with HaxeFlixel
Exec=/usr/local/bin/$pkg_name
Terminal=false
Type=Application
Categories=Game;AudioVideo;
EOF

    cat > "$stage_dir/DEBIAN/control" <<EOF
Package: $pkg_name
Version: $version
Section: games
Priority: optional
Architecture: $deb_arch
Maintainer: FNF V-Slice Builder <builder@localhost>
Depends: libc6, libstdc++6, libgl1, libopenal1, libvlc5
Description: Friday Night Funkin' V-Slice ($FUNKIN_VERSION) compiled for $deb_arch
EOF

    local out_deb="$OUT_DIR/${pkg_name}_${version}_${deb_arch}.deb"
    dpkg-deb --build --root-owner-group "$stage_dir" "$out_deb"
    rm -rf "$stage_dir"
    log "Created Debian package: $out_deb"
}

# ------------------------------------------------------------------------------
# Target 1 & 2: Linux ARM64 / Linux ARM32 (Native or QEMU User-Mode Chroot)
# ------------------------------------------------------------------------------
build_linux_arm_native() {
    local deb_arch="$1"   # arm64 or armhf
    local lime_arch="$2"  # -64 or -arm
    local hxcpp_def="$3"  # -DHXCPP_ARM64 -DHXCPP_LINUX_ARM64 or -DHXCPP_ARMV7 -DHXCPP_LINUX_ARMV7

    setup_haxelibs_and_lime

    cd "$SRC_DIR"
    export HXCPP_COMPILE_THREADS="$(nproc)"
    log "Rebuilding Lime native binaries for Linux ($deb_arch)..."
    if ! haxelib run lime rebuild linux "$lime_arch" $hxcpp_def -nocffi ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}; then
        log "Retrying lime rebuild linux with -rpi flag for ARM64/ARM32 Linux..."
        if [[ "$deb_arch" == "arm64" ]]; then
            haxelib run lime rebuild linux -rpi -64 $hxcpp_def -nocffi ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}                 || haxelib run lime rebuild linux -rpi -arm64 $hxcpp_def -nocffi ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}
        else
            haxelib run lime rebuild linux -rpi -armv7 $hxcpp_def -nocffi ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}
        fi
    fi

    log "Compiling FNF V-Slice for Linux ($deb_arch)..."
    haxelib run lime build linux "$BUILD_MODE" "$lime_arch" $hxcpp_def ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}

    local mode_dir="release"
    [[ "$BUILD_MODE" == "-debug" ]] && mode_dir="debug"
    local bin_dir="$SRC_DIR/export/$mode_dir/linux/bin"
    [[ -d "$bin_dir" ]] || die "Expected Linux build output not found at $bin_dir"

    package_deb "$bin_dir" "$deb_arch"
}

cleanup_chroot() {
    local dir="${CHROOT_ROOTFS_DIR:-}"
    [[ -n "$dir" ]] || return 0
    sudo umount -lf "$dir/build/Funkin" 2>/dev/null || true
    sudo umount -lf "$dir/build/out" 2>/dev/null || true
    sudo umount -lf "$dir/dev" 2>/dev/null || true
    sudo umount -lf "$dir/proc" 2>/dev/null || true
    sudo umount -lf "$dir/sys" 2>/dev/null || true
}

build_linux_arm_via_qemu() {
    local deb_arch="$1"     # arm64 or armhf
    local qemu_bin="$2"     # qemu-aarch64-static or qemu-arm-static
    local hxcpp_def="$3"
    local lime_arch="$4"
    CHROOT_ROOTFS_DIR="$HOME/.cache/fnf-vslice-rootfs-$deb_arch"

    log "Host is $HOST_ARCH (not $deb_arch). Setting up QEMU chroot ($qemu_bin)..."
    if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get install -y qemu-user-static binfmt-support debootstrap
        sudo update-binfmts --enable qemu-aarch64 2>/dev/null || true
        sudo update-binfmts --enable qemu-arm 2>/dev/null || true
    else
        die "QEMU user-mode chroot setup requires debootstrap and qemu-user-static."
    fi

    if [[ ! -d "$CHROOT_ROOTFS_DIR/usr" ]]; then
        # Debian Trixie provides prebuilt Haxe 4.3.7 + Neko 2.4.1 packages for both arm64 and armhf
        log "Bootstrapping Debian Trixie $deb_arch rootfs in $CHROOT_ROOTFS_DIR..."
        sudo mkdir -p "$CHROOT_ROOTFS_DIR"
        sudo debootstrap --arch="$deb_arch" --foreign trixie "$CHROOT_ROOTFS_DIR" http://deb.debian.org/debian
        sudo cp "$(command -v "$qemu_bin")" "$CHROOT_ROOTFS_DIR/usr/bin/"
        sudo chroot "$CHROOT_ROOTFS_DIR" /debootstrap/debootstrap --second-stage
    else
        sudo cp "$(command -v "$qemu_bin")" "$CHROOT_ROOTFS_DIR/usr/bin/" || true
    fi

    sudo mkdir -p "$CHROOT_ROOTFS_DIR/build/Funkin" "$CHROOT_ROOTFS_DIR/build/out"
    sudo mount --bind /dev "$CHROOT_ROOTFS_DIR/dev" || true
    sudo mount --bind /proc "$CHROOT_ROOTFS_DIR/proc" || true
    sudo mount --bind /sys "$CHROOT_ROOTFS_DIR/sys" || true
    sudo mount --bind "$SRC_DIR" "$CHROOT_ROOTFS_DIR/build/Funkin"
    sudo mount --bind "$OUT_DIR" "$CHROOT_ROOTFS_DIR/build/out"
    sudo cp /etc/resolv.conf "$CHROOT_ROOTFS_DIR/etc/resolv.conf"

    trap cleanup_chroot EXIT

    local mode_dir="release"
    [[ "$BUILD_MODE" == "-debug" ]] && mode_dir="debug"

    log "Running inside QEMU $deb_arch chroot to install deps and compile FNF V-Slice..."
    sudo chroot "$CHROOT_ROOTFS_DIR" /bin/bash -e <<CHROOT_EOF
export DEBIAN_FRONTEND=noninteractive
export HOME=/root
export HAXELIB_PATH=/root/haxelib
export HXCPP_COMPILE_THREADS=$(nproc)

apt-get update
apt-get install -y git curl wget unzip xz-utils build-essential python3 g++ gcc make cmake pkg-config \
    libgl1-mesa-dev libglu1-mesa-dev libasound2-dev libx11-dev libxext-dev libxi-dev \
    libxrandr-dev libxinerama-dev libxss-dev libxfixes-dev libxtst-dev libxkbcommon-dev libpulse-dev libxcursor-dev libdbus-1-dev libdrm-dev \
    libgbm-dev libudev-dev libwayland-dev libpipewire-0.3-dev libvlc-dev libvlccore-dev \
    neko neko-dev haxe

echo "Chroot Haxe version: \$(haxe --version)"

mkdir -p /root/haxelib
haxelib setup /root/haxelib
git config --global advice.detachedHead false || true

cd /build/Funkin
touch .env

haxelib --global git haxelib https://github.com/FunkinCrew/haxelib.git --quiet || true
haxelib --global git hmm https://github.com/FunkinCrew/hmm.git --quiet || true
haxelib --global install hmm --quiet || true
haxelib --global run hmm setup --quiet || true

if ! haxelib --global run hmm install -q; then
    echo "hmm install hit a git checkout issue; pre-seeding git dependencies from hmm.json..."
    python3 - <<'PYEOF'
import json, os, subprocess
with open("hmm.json") as f:
    data = json.load(f)
os.makedirs(".haxelib", exist_ok=True)
for dep in data.get("dependencies", []):
    if dep.get("type") != "git":
        continue
    name, url = dep["name"], dep["url"]
    ref = dep.get("ref") or dep.get("branch") or "HEAD"
    lib_dir = os.path.join(".haxelib", name.replace(".", ","))
    git_dir = os.path.join(lib_dir, "git")
    os.makedirs(lib_dir, exist_ok=True)
    if not os.path.exists(os.path.join(git_dir, ".git")):
        subprocess.run(["git", "clone", "--filter=blob:none", url, git_dir], check=True)
    else:
        subprocess.run(["git", "-C", git_dir, "fetch", "--all", "--tags"], check=False)
    res = subprocess.run(["git", "-C", git_dir, "checkout", ref], check=False)
    if res.returncode != 0:
        subprocess.run(["git", "-C", git_dir, "fetch", "--unshallow"], check=False)
        subprocess.run(["git", "-C", git_dir, "fetch", "origin", ref], check=False)
        subprocess.run(["git", "-C", git_dir, "checkout", ref], check=True)
    with open(os.path.join(lib_dir, ".current"), "w") as cf:
        cf.write("git")
PYEOF
    haxelib --global run hmm install -q
fi

haxelib --global fixrepo || true

if [ -d ".haxelib/hxcpp/git/tools/hxcpp" ]; then
    (cd .haxelib/hxcpp/git/tools/hxcpp && haxe compile.hxml)
fi
if [ -d ".haxelib/lime/git" ]; then
    git -C .haxelib/lime/git submodule update --init --recursive --depth 1 || true
fi
python3 - <<'PYINNER'
import os
arm_guard = "\n/* FNF_ARM_PATCHED */\n#if defined(__aarch64__) || defined(__arm__)\n#undef HAVE_CPUID_H\n#undef HAVE_SSE\n#undef HAVE_SSE2\n#undef HAVE_SSE3\n#undef HAVE_SSE4_1\n#endif\n"
for root, _, files in os.walk(".haxelib/lime/git/project/lib/openal"):
    for fn in files:
        if fn in ("config.h", "config_simd.h", "cpu_caps.cpp"):
            p = os.path.join(root, fn)
            with open(p, "r", encoding="utf-8", errors="ignore") as f:
                c = f.read()
            if "FNF_ARM_PATCHED" in c:
                continue
            if fn == "cpu_caps.cpp":
                c = "/* FNF_ARM_PATCHED */\n" + c.replace(
                    "#include <cpuid.h>",
                    "#if defined(__x86_64__) || defined(__i386__)\n#include <cpuid.h>\n#endif"
                )
            else:
                c = c + arm_guard
            with open(p, "w", encoding="utf-8") as f:
                f.write(c)
PYINNER

haxelib --always run lime setup -nocffi
haxelib run lime rebuild tools -nocffi || true
haxelib run lime rebuild hxcpp -nocffi || true
if ! haxelib run lime rebuild linux $lime_arch $hxcpp_def -nocffi ${EXTRA_DEFINES[*]:-}; then
    if [ "$deb_arch" = "arm64" ]; then
        haxelib run lime rebuild linux -rpi -64 $hxcpp_def -nocffi ${EXTRA_DEFINES[*]:-}             || haxelib run lime rebuild linux -rpi -arm64 $hxcpp_def -nocffi ${EXTRA_DEFINES[*]:-}
    else
        haxelib run lime rebuild linux -rpi -armv7 $hxcpp_def -nocffi ${EXTRA_DEFINES[*]:-}
    fi
fi
haxelib run lime build linux $BUILD_MODE $lime_arch $hxcpp_def ${EXTRA_DEFINES[*]:-}
CHROOT_EOF

    cleanup_chroot
    trap - EXIT

    local bin_dir="$SRC_DIR/export/$mode_dir/linux/bin"
    [[ -d "$bin_dir" ]] || die "QEMU Linux build output not found at $bin_dir"
    package_deb "$bin_dir" "$deb_arch"
}

# ------------------------------------------------------------------------------
# Target 3: Android ARMv7 -> .apk
# ------------------------------------------------------------------------------
build_android_armv7() {
    log "Installing Java JDK 17 and Android SDK/NDK..."
    if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get install -y openjdk-17-jdk unzip wget
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y java-17-openjdk-devel unzip wget
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -Sy --needed --noconfirm jdk17-openjdk unzip wget
    fi

    local android_sdk="$HOME/Android/Sdk"
    if [[ -n "${ANDROID_HOME:-}" && -w "${ANDROID_HOME}" ]]; then
        android_sdk="$ANDROID_HOME"
    fi

    local cmdline_dir="$android_sdk/cmdline-tools/latest"
    mkdir -p "$cmdline_dir"

    if [[ ! -x "$cmdline_dir/bin/sdkmanager" ]]; then
        log "Downloading Android Command Line Tools..."
        local tmp_zip="/tmp/android-cmdline-tools.zip"
        wget -qO "$tmp_zip" "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
        local tmp_ext
        tmp_ext="$(mktemp -d)"
        unzip -qo "$tmp_zip" -d "$tmp_ext"
        cp -a "$tmp_ext/cmdline-tools/"* "$cmdline_dir/"
        rm -rf "$tmp_zip" "$tmp_ext"
    fi

    export ANDROID_HOME="$android_sdk"
    export ANDROID_SDK_ROOT="$android_sdk"
    export JAVA_HOME
    JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"
    export PATH="$cmdline_dir/bin:$android_sdk/platform-tools:$PATH"
    export GRADLE_OPTS="-Dorg.gradle.daemon=false -Xmx4g"

    yes | sdkmanager --licenses >/dev/null 2>&1 || true
    sdkmanager --install \
        "platform-tools" \
        "platforms;android-29" \
        "platforms;android-35" \
        "build-tools;35.0.0" \
        "ndk;29.0.13113456"

    export ANDROID_NDK_ROOT="$android_sdk/ndk/29.0.13113456"
    export ANDROID_NDK_DIR="$ANDROID_NDK_ROOT"
    export NDK_ROOT="$ANDROID_NDK_ROOT"
    export NDK_DIR="$ANDROID_NDK_ROOT"

    local ndk_bin="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin"
    if [[ -d "$ndk_bin" ]]; then
        export PATH="$ndk_bin:$PATH"
    fi

    if is_host_arm64 && command -v apt-get >/dev/null 2>&1; then
        log "Host is aarch64; ensuring qemu-user-static is installed to run x86_64 Android NDK tools..."
        sudo apt-get install -y qemu-user-static binfmt-support clang || true
        sudo update-binfmts --enable qemu-x86_64 2>/dev/null || true
    fi

    setup_haxelibs_and_lime

    mkdir -p "$HOME/.lime"
    cat > "$HOME/.lime/config.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<config>
    <set name="ANDROID_SDK" value="$ANDROID_HOME" />
    <set name="ANDROID_NDK_ROOT" value="$ANDROID_NDK_ROOT" />
    <set name="JAVA_HOME" value="$JAVA_HOME" />
    <set name="ANDROID_SETUP" value="true" />
</config>
EOF

    cd "$SRC_DIR"
    export HXCPP_COMPILE_THREADS="$(nproc)"
    log "Building host Linux lime.ndll (needed by Lime CLI tools during APK packaging)..."
    haxelib run lime rebuild linux -nocffi

    log "Rebuilding Lime Android binaries for ARMv7..."
    haxelib run lime rebuild android -armv7 -DHXCPP_ARMV7 -nocffi ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}
    if grep -q "EXCLUDE_ARM64" "$SRC_DIR/project.hxp" 2>/dev/null; then
        log "Detected EXCLUDE_ARM64 in project.hxp; building ARMv7-only APK..."
        EXTRA_DEFINES+=("-DEXCLUDE_ARM64")
    else
        log "Rebuilding Lime Android ARM64 binary (required by project.hxp)..."
        haxelib run lime rebuild android -arm64 -DHXCPP_ARM64 -nocffi ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}
    fi

    if [[ -z "${ADMOB_APP_ID:-}" ]] && ! grep -q '^ADMOB_APP_ID=' "$SRC_DIR/.env" 2>/dev/null; then
        log "ADMOB_APP_ID not set; adding -DNO_FEATURE_MOBILE_ADVERTISEMENTS..."
        EXTRA_DEFINES+=("-DNO_FEATURE_MOBILE_ADVERTISEMENTS")
    fi

    log "Building FNF V-Slice APK for Android ARMv7..."
    haxelib run lime build android "$BUILD_MODE" -armv7 -DHXCPP_ARMV7 ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}

    local apk_found
    apk_found="$(find "$SRC_DIR/export" -type f -name "*.apk" | head -n 1 || true)"
    [[ -n "$apk_found" ]] || die "APK build succeeded but no .apk found in $SRC_DIR/export"

    local out_apk="$OUT_DIR/fnf-vslice-${FUNKIN_VERSION}-armv7.apk"
    cp -f "$apk_found" "$out_apk"
    log "Created Android APK: $out_apk"
}

# ------------------------------------------------------------------------------
# Target 4: Windows ARM64 -> .exe
# ------------------------------------------------------------------------------
build_windows_arm64_llvm_mingw() {
    local mingw_dir="$HOME/.local/llvm-mingw"
    if [[ ! -x "$mingw_dir/bin/aarch64-w64-mingw32-clang++" ]]; then
        log "Downloading llvm-mingw ($LLVM_MINGW_VERSION) for Windows ARM64 cross-compilation..."
        local arch_tag="x86_64"
        is_host_arm64 && arch_tag="aarch64"
        local url="https://github.com/mstorsjo/llvm-mingw/releases/download/${LLVM_MINGW_VERSION}/llvm-mingw-${LLVM_MINGW_VERSION}-ucrt-ubuntu-20.04-${arch_tag}.tar.xz"
        local tmp_tar="/tmp/llvm-mingw.tar.xz"
        wget -qO "$tmp_tar" "$url" || die "Failed to download llvm-mingw from $url"
        mkdir -p "$mingw_dir"
        tar -xJf "$tmp_tar" -C "$mingw_dir" --strip-components=1
        rm -f "$tmp_tar"
    fi

    export PATH="$mingw_dir/bin:$PATH"
    export MINGW_ROOT="$mingw_dir"
    export HXCPP_CLANG=1
    export CC="aarch64-w64-mingw32-clang"
    export CXX="aarch64-w64-mingw32-clang++"
    export AR="aarch64-w64-mingw32-ar"
    export RANLIB="aarch64-w64-mingw32-ranlib"

    setup_haxelibs_and_lime

    cd "$SRC_DIR"
    export HXCPP_COMPILE_THREADS="$(nproc)"
    log "Building host Linux lime.ndll (needed by Lime CLI tools)..."
    haxelib run lime rebuild linux -nocffi

    log "Rebuilding Lime for Windows ARM64 (-Dmingw -arm64 -DHXCPP_ARM64)..."
    haxelib run lime rebuild windows -Dmingw -arm64 -DHXCPP_ARM64 -nocffi \
        -DCC=aarch64-w64-mingw32-clang -DCXX=aarch64-w64-mingw32-clang++ \
        ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}

    log "Building FNF V-Slice Windows ARM64 (.exe)..."
    haxelib run lime build windows "$BUILD_MODE" -Dmingw -arm64 -DHXCPP_ARM64 \
        -DCC=aarch64-w64-mingw32-clang -DCXX=aarch64-w64-mingw32-clang++ \
        ${EXTRA_DEFINES[@]+"${EXTRA_DEFINES[@]}"}

    local exe_found
    exe_found="$(find "$SRC_DIR/export" -type f -name "Funkin.exe" | head -n 1 || true)"
    [[ -n "$exe_found" ]] || die "Windows ARM64 build finished but Funkin.exe was not found."

    local mode_dir="release"
    [[ "$BUILD_MODE" == "-debug" ]] && mode_dir="debug"
    local win_out="$OUT_DIR/fnf-vslice-${FUNKIN_VERSION}-win-arm64"
    mkdir -p "$win_out"
    cp -a "$SRC_DIR/export/$mode_dir/windows/bin/." "$win_out/"
    log "Created Windows ARM64 build with .exe at: $win_out/Funkin.exe"
}

build_windows_arm64_qemu_vm() {
    [[ -f "$WIN_QCOW2_PATH" ]] || die "Windows ARM64 QCOW2 image not found at: $WIN_QCOW2_PATH"

    if ! command -v qemu-system-aarch64 >/dev/null 2>&1; then
        log "Installing qemu-system-arm..."
        if command -v apt-get >/dev/null 2>&1; then
            sudo apt-get install -y qemu-system-arm qemu-efi-aarch64
        elif command -v dnf >/dev/null 2>&1; then
            sudo dnf install -y qemu-system-aarch64 edk2-aarch64
        elif command -v pacman >/dev/null 2>&1; then
            sudo pacman -Sy --needed --noconfirm qemu-system-aarch64 edk2-aarch64
        fi
    fi

    local accel_flags="-cpu cortex-a72"
    if is_host_arm64 && [[ -w /dev/kvm ]]; then
        accel_flags="-enable-kvm -cpu host"
    fi

    local share_dir="$SRC_DIR"
    log "Launching QEMU Windows ARM64 VM (shared source at $share_dir)..."
    log "Inside the Windows ARM64 VM, run:"
    log "  lime rebuild windows -arm64 -DHXCPP_ARM64"
    log "  lime build windows $BUILD_MODE -arm64 -DHXCPP_ARM64 ${EXTRA_DEFINES[*]:-}"

    qemu-system-aarch64 \
        -M virt $accel_flags -smp 4 -m 8G \
        -drive if=pflash,format=raw,readonly=on,file=/usr/share/AAVMF/AAVMF_CODE.fd \
        -drive file="$WIN_QCOW2_PATH",if=virtio,format=qcow2 \
        -netdev user,id=net0,smb="$share_dir" -device virtio-net-pci,netdev=net0 \
        -device ramfb -device qemu-xhci -device usb-kbd -device usb-tablet
}

# ------------------------------------------------------------------------------
# Main Execution
# ------------------------------------------------------------------------------
main() {
    parse_args "$@"

    if [[ "$USE_CLI" == true ]]; then
        show_cli_ui
    else
        ensure_whiptail
        show_whiptail_ui
    fi

    log "Starting FNF V-Slice ($FUNKIN_VERSION) build for $TARGET_ARCH on host $HOST_ARCH"
    if needs_qemu_chroot; then
        install_host_minimal_packages
    else
        install_base_packages
        install_haxe_and_neko
    fi

    prepare_funkin_source

    case "$TARGET_ARCH" in
        linux-arm64)
            if is_host_arm64; then
                build_linux_arm_native "arm64" "-arm64" "-DHXCPP_ARM64 -DHXCPP_LINUX_ARM64"
            else
                build_linux_arm_via_qemu "arm64" "qemu-aarch64-static" "-DHXCPP_ARM64 -DHXCPP_LINUX_ARM64" "-arm64"
            fi
            ;;
        linux-arm32)
            if is_host_arm32; then
                build_linux_arm_native "armhf" "-armv7" "-DHXCPP_ARMV7 -DHXCPP_LINUX_ARMV7"
            else
                build_linux_arm_via_qemu "armhf" "qemu-arm-static" "-DHXCPP_ARMV7 -DHXCPP_LINUX_ARMV7" "-armv7"
            fi
            ;;
        android-armv7)
            build_android_armv7
            ;;
        windows-arm64)
            if [[ "$WIN_ARM_METHOD" == "qemu-vm" ]]; then
                build_windows_arm64_qemu_vm
            else
                build_windows_arm64_llvm_mingw
            fi
            ;;
        *)
            die "Unknown target: $TARGET_ARCH"
            ;;
    esac

    if [[ "$USE_CLI" == true ]]; then
        log "Build complete! Output directory: $OUT_DIR"
    else
        whiptail --title "Build Complete" --backtitle "$BACKTITLE" \
            --msgbox "FNF V-Slice ($FUNKIN_VERSION) build for '$TARGET_ARCH' finished!\n\nOutput directory:\n$OUT_DIR\n\nBuild log:\n$LOG_FILE" 13 72
    fi
}

main "$@"
