#!/usr/bin/env bash
# =============================================================================
# ThinkPad X270 Setup (Shared T480-Standard Fan Control + X270 Extras)
# =============================================================================
# Usage:
#   ./thinkpad/x270/setup-x270.sh                # Shared fan control + X270 extras
#   ./thinkpad/x270/setup-x270.sh --extras-only  # Only battery monitor, BD-PROCHOT & backlight rule
#   ./thinkpad/x270/setup-x270.sh --no-packages  # Skip package installs in fan control setup
#   ./thinkpad/x270/setup-x270.sh --dry-run      # Preview actions without making changes
# =============================================================================

set -euo pipefail

X270_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FANCONTROL_SCRIPT="$X270_DIR/../fancontrol/setup-fancontrol.sh"

WITH_FANCONTROL=true
DO_PACKAGES=true
DRY_RUN=false

for arg in "$@"; do
    case "$arg" in
        --extras-only) WITH_FANCONTROL=false ;;
        --no-packages) DO_PACKAGES=false ;;
        --dry-run)     DRY_RUN=true ;;
        -h|--help)
            sed -n '2,10p' "$0"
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

run() {
    if $DRY_RUN; then
        printf "  [dry-run] %s\n" "$*"
    else
        "$@"
    fi
}

# 1. Shared T480-standard fan control & temperature monitor
if $WITH_FANCONTROL && [[ -x "$FANCONTROL_SCRIPT" ]]; then
    fc_args=()
    $DO_PACKAGES || fc_args+=(--no-packages)
    $DRY_RUN     && fc_args+=(--dry-run)
    "$FANCONTROL_SCRIPT" "${fc_args[@]}"
elif $WITH_FANCONTROL; then
    warn "Shared fancontrol installer not found at $FANCONTROL_SCRIPT; skipping."
fi

# 2. External battery safety cutoff monitor (user-level)
log "Installing ThinkPad X270 external battery monitor..."
run mkdir -p "$HOME/bin" "$HOME/.config/systemd/user"
run cp "$X270_DIR/battery-monitor/check-external-battery.sh" "$HOME/bin/check-external-battery.sh"
run chmod +x "$HOME/bin/check-external-battery.sh"
run cp "$X270_DIR/battery-monitor/check-external-battery.service" "$HOME/.config/systemd/user/check-external-battery.service"

if command -v systemctl >/dev/null 2>&1; then
    run systemctl --user daemon-reload
    run systemctl --user enable --now check-external-battery.service
else
    warn "systemctl not found; enable check-external-battery.service manually."
fi

# 3. System-level tweaks (BD PROCHOT + backlight udev rule)
log "Installing system-level BD PROCHOT service & backlight udev rule (requires sudo)..."
run sudo "$X270_DIR/bdprochot/install-service.sh"
run sudo cp "$X270_DIR/udev/99-backlight.rules" /etc/udev/rules.d/99-backlight.rules
run sudo udevadm control --reload-rules

log "ThinkPad X270 setup complete."
