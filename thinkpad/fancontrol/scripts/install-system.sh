#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "Error: install-system.sh must be run as root (use: sudo $0)" >&2
  exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"

LIB_DIR="/usr/local/lib/thinkpad-fancontrol"
DOC_DIR="/usr/local/share/doc/thinkpad-fancontrol"
rm -rf /usr/local/share/doc/thinkpad-t480-fancontrol

echo "Installing Python package to $LIB_DIR..."
rm -rf "$LIB_DIR"
mkdir -p "$LIB_DIR"
cp -r "$PROJECT_DIR/thinkpad_fancontrol" "$LIB_DIR/"

cat > /usr/local/bin/thinkpad-fand <<'EOF'
#!/usr/bin/python3
import sys
sys.path.insert(0, "/usr/local/lib/thinkpad-fancontrol")
from thinkpad_fancontrol.daemon import main
raise SystemExit(main())
EOF
chmod 0755 /usr/local/bin/thinkpad-fand

cat > /usr/local/bin/thinkpad-fanctl <<'EOF'
#!/usr/bin/python3
import sys
sys.path.insert(0, "/usr/local/lib/thinkpad-fancontrol")
from thinkpad_fancontrol.cli import main
raise SystemExit(main())
EOF
chmod 0755 /usr/local/bin/thinkpad-fanctl

echo "Installing modprobe.d, D-Bus, PolicyKit, and systemd units..."
install -D -m 0644 "$PROJECT_DIR/system/modprobe.d/thinkpad_acpi.conf" \
  /etc/modprobe.d/thinkpad_acpi.conf

install -d -m 0755 /etc/thinkpad-fancontrol
if [[ ! -f /etc/thinkpad-fancontrol/config.json ]]; then
  install -m 0644 "$PROJECT_DIR/system/config/config.json" /etc/thinkpad-fancontrol/config.json
else
  install -m 0644 "$PROJECT_DIR/system/config/config.json" /etc/thinkpad-fancontrol/config.json.default
  echo "Preserved existing /etc/thinkpad-fancontrol/config.json (wrote config.json.default)"
fi

install -D -m 0644 "$PROJECT_DIR/system/dbus-1/system.d/org.thinkpad.FanControl.conf" \
  /etc/dbus-1/system.d/org.thinkpad.FanControl.conf

install -D -m 0644 "$PROJECT_DIR/system/polkit-1/actions/org.thinkpad.FanControl.policy" \
  /usr/share/polkit-1/actions/org.thinkpad.FanControl.policy

install -D -m 0644 "$PROJECT_DIR/system/systemd/thinkpad-fancontrol.service" \
  /etc/systemd/system/thinkpad-fancontrol.service

install -D -m 0644 "$PROJECT_DIR/README.md" "$DOC_DIR/README.md"

if command -v restorecon >/dev/null 2>&1; then
  restorecon -RF \
    "$LIB_DIR" \
    /usr/local/bin/thinkpad-fand \
    /usr/local/bin/thinkpad-fanctl \
    /etc/modprobe.d/thinkpad_acpi.conf \
    /etc/thinkpad-fancontrol \
    /etc/dbus-1/system.d/org.thinkpad.FanControl.conf \
    /usr/share/polkit-1/actions/org.thinkpad.FanControl.policy \
    /etc/systemd/system/thinkpad-fancontrol.service || true
fi

systemctl reload dbus.service >/dev/null 2>&1 || systemctl reload dbus-broker.service >/dev/null 2>&1 || true
systemctl daemon-reload
systemctl enable --now thinkpad-fancontrol.service

echo
systemctl --no-pager --full status thinkpad-fancontrol.service || true

if [[ -r /sys/module/thinkpad_acpi/parameters/fan_control ]]; then
  param="$(cat /sys/module/thinkpad_acpi/parameters/fan_control)"
  if [[ "$param" != "Y" && "$param" != "1" ]]; then
    cat <<'EOF'

NOTE: thinkpad_acpi currently has fan_control=N loaded in memory.
/etc/modprobe.d/thinkpad_acpi.conf has been installed for future boots.
The daemon starts cleanly in standard EC auto / monitor-only mode.
To enable manual/curve fan control without rebooting:
  sudo modprobe -r thinkpad_acpi && sudo modprobe thinkpad_acpi
  sudo systemctl restart thinkpad-fancontrol.service
(If thinkpad_acpi is in use and refuses to unload, simply reboot.)
EOF
  fi
fi
