#!/usr/bin/env bash
# =============================================================================
# Optional ThinkPad X220 Safe Fan Control & Plasma Tray Installer
# =============================================================================
# Usage:
#   ./x220/setup-x220.sh                # Install deps, Plasma QML plugin/widgets, and daemon
#   ./x220/setup-x220.sh --user-only    # Only build/install Plasma QML plugin & widgets (no sudo)
#   ./x220/setup-x220.sh --no-packages  # Skip installing system build/runtime packages
#   ./x220/setup-x220.sh --dry-run      # Preview actions without making changes
# =============================================================================

set -euo pipefail

X220_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FANCONTROL_DIR="$X220_DIR/fancontrol"

DO_PACKAGES=true
USER_ONLY=false
DRY_RUN=false

for arg in "$@"; do
    case "$arg" in
        --no-packages) DO_PACKAGES=false ;;
        --user-only)   USER_ONLY=true ;;
        --dry-run)     DRY_RUN=true ;;
        -h|--help)
            sed -n '2,9p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

log()  { printf "\033[1;36m==>\033[0m %s\n" "$*"; }
warn() { printf "\033[1;33m[warn]\033[0m %s\n" "$*" >&2; }
has()  { command -v "$1" >/dev/null 2>&1; }

run() {
    if $DRY_RUN; then
        printf "  [dry-run] %s\n" "$*"
    else
        "$@"
    fi
}

install_x220_packages() {
    local pm=""
    if   has dnf;     then pm="dnf"
    elif has pacman;  then pm="pacman"
    elif has apt-get; then pm="apt"
    elif has zypper;  then pm="zypper"
    else
        warn "Unsupported package manager. Ensure cmake, g++, Qt6 Base/Declarative/DBus dev, python3-dbus, python3-gobject, and python3-systemd are installed."
        return
    fi

    log "Installing ThinkPad X220 fan control build/runtime packages ($pm)..."
    case "$pm" in
        dnf)
            run sudo dnf install -y \
                cmake gcc-c++ qt6-qtbase-devel qt6-qtdeclarative-devel \
                python3-dbus python3-gobject python3-systemd dbus-daemon || true
            ;;
        pacman)
            run sudo pacman -Sy --needed --noconfirm \
                cmake gcc qt6-base qt6-declarative \
                python-dbus python-gobject python-systemd dbus || true
            ;;
        apt)
            run sudo apt-get update
            run sudo apt-get install -y \
                cmake g++ qt6-base-dev qt6-declarative-dev \
                python3-dbus python3-gi python3-systemd dbus || true
            ;;
        zypper)
            run sudo zypper --non-interactive install \
                cmake gcc-c++ qt6-base-devel qt6-qtdeclarative-devel \
                python3-dbus-python python3-gobject python3-systemd dbus-1 || true
            ;;
    esac
}

if $DO_PACKAGES; then
    install_x220_packages
fi

log "Installing user-level Qt6 QML D-Bus plugin and Plasma widgets..."
run "$FANCONTROL_DIR/scripts/install-user.sh"

if ! $USER_ONLY; then
    log "Installing system fan control daemon, PolicyKit, D-Bus, and modprobe config (requires sudo)..."
    run sudo "$FANCONTROL_DIR/scripts/install-system.sh"
    run sudo systemctl restart thinkpad-fancontrol.service
fi

if ! $DRY_RUN && [ "${XDG_CURRENT_DESKTOP:-}" = "KDE" ] && has systemctl; then
    if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
        log "Restarting plasma-plasmashell.service to load updated QML & D-Bus plugin..."
        systemctl --user restart plasma-plasmashell.service || true
    fi
fi

log "ThinkPad X220 fan control setup complete."
