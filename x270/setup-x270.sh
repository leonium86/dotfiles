#!/usr/bin/env bash
# =============================================================================
# Optional ThinkPad X270 Hardware & Service Extras Installer
# =============================================================================
# Installs:
#   1. External battery safety cutoff monitor (user systemd service)
#   2. BD PROCHOT boot + sleep/wake fix (requires sudo)
#   3. Backlight udev rule (requires sudo)
# =============================================================================

set -euo pipefail

X270_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log()  { printf "\033[1;36m==>\033[0m %s\n" "$*"; }

# 1. External battery monitor (user-level)
log "Installing ThinkPad X270 external battery monitor..."
mkdir -p "$HOME/bin" "$HOME/.config/systemd/user"
cp "$X270_DIR/battery-monitor/check-external-battery.sh" "$HOME/bin/check-external-battery.sh"
chmod +x "$HOME/bin/check-external-battery.sh"
cp "$X270_DIR/battery-monitor/check-external-battery.service" "$HOME/.config/systemd/user/check-external-battery.service"

systemctl --user daemon-reload
systemctl --user enable --now check-external-battery.service

# 2. System-level tweaks (BD PROCHOT + backlight udev rule)
log "Installing system-level BD PROCHOT service & backlight udev rule (requires sudo)..."
sudo "$X270_DIR/bdprochot/install-service.sh"
sudo cp "$X270_DIR/udev/99-backlight.rules" /etc/udev/rules.d/99-backlight.rules
sudo udevadm control --reload-rules

log "ThinkPad X270 extras installed."
