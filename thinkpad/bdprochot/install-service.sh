#!/bin/bash
set -e

if [ "$EUID" -ne 0 ]; then
    echo "Error: Please run as root (e.g. sudo $0)" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Installing /usr/local/bin/bdprochot..."
cp "$SCRIPT_DIR/bdprochot" /usr/local/bin/bdprochot
chmod 755 /usr/local/bin/bdprochot

echo "Installing systemd boot service..."
cp "$SCRIPT_DIR/disable-bdprochot.service" /etc/systemd/system/disable-bdprochot.service
chmod 644 /etc/systemd/system/disable-bdprochot.service
systemctl daemon-reload
systemctl enable disable-bdprochot.service

echo "Installing suspend/resume hook..."
cp "$SCRIPT_DIR/disable-bdprochot-sleep.sh" /usr/lib/systemd/system-sleep/disable-bdprochot.sh
chmod 755 /usr/lib/systemd/system-sleep/disable-bdprochot.sh

echo "Disabling BD PROCHOT immediately..."
/usr/local/bin/bdprochot off

echo "Done! BD PROCHOT is now disabled and will remain disabled across reboots and sleep/wake cycles."
