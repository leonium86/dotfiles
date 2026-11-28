#!/usr/bin/env bash
# =============================================================================
# Optional ThinkPad & Laptop Extras Installer
# =============================================================================
# Installs:
#   1. External battery safety cutoff monitor (user systemd service)
#   2. Rclone Google Drive mount user service (requires `rclone config` for `gdrive:`)
#   3. BD PROCHOT boot + sleep/wake fix (requires sudo)
#   4. Backlight udev rule (requires sudo)
# =============================================================================

set -euo pipefail

THINKPAD_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log()  { printf "\033[1;36m==>\033[0m %s\n" "$*"; }
warn() { printf "\033[1;33m[warn]\033[0m %s\n" "$*" >&2; }

# 1. External battery monitor (user-level)
log "Installing ThinkPad external battery monitor..."
mkdir -p "$HOME/bin" "$HOME/.config/systemd/user"
cp "$THINKPAD_DIR/battery-monitor/check-external-battery.sh" "$HOME/bin/check-external-battery.sh"
chmod +x "$HOME/bin/check-external-battery.sh"
cp "$THINKPAD_DIR/battery-monitor/check-external-battery.service" "$HOME/.config/systemd/user/check-external-battery.service"

# 2. Rclone Google Drive mount unit (user-level; config/tokens are NOT stored in git)
log "Installing rclone-gdrive user systemd unit..."
mkdir -p "$HOME/GoogleDrive"
cp "$THINKPAD_DIR/rclone-gdrive/rclone-gdrive.service" "$HOME/.config/systemd/user/rclone-gdrive.service"

systemctl --user daemon-reload
systemctl --user enable --now check-external-battery.service

if command -v rclone >/dev/null 2>&1 && rclone listremotes 2>/dev/null | grep -qx "gdrive:"; then
    systemctl --user enable --now rclone-gdrive.service
else
    systemctl --user enable rclone-gdrive.service || true
    warn "rclone remote 'gdrive:' not configured yet. Run 'rclone config' then 'systemctl --user start rclone-gdrive.service'."
fi

# 3. System-level tweaks (BD PROCHOT + backlight udev rule)
log "Installing system-level BD PROCHOT service & backlight udev rule (requires sudo)..."
sudo "$THINKPAD_DIR/bdprochot/install-service.sh"
sudo cp "$THINKPAD_DIR/udev/99-backlight.rules" /etc/udev/rules.d/99-backlight.rules
sudo udevadm control --reload-rules

log "ThinkPad extras installed."
