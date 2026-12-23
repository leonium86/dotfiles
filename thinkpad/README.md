# ThinkPad Tooling (`thinkpad/`)

Shared ThinkPad setup built around the **ThinkPad T480** standard baseline — preserving normal ThinkPad behavior (no `tuned-ppd`/power-profile coupling, and no sleep-mode, CPU governor, RAPL, undervolt, or battery-threshold changes).

## Install

```bash
# T480 (standard baseline)
./install.sh --with-kde --with-fancontrol   # alias: --with-t480

# X270 (shared T480 standard + X270 extras)
./install.sh --with-kde --with-x270
```

See the module guides for standalone flags and details:
- **[`fancontrol/`](fancontrol/README.md)** — shared safe systemd/D-Bus daemon (`thinkpad-fand`), CLI (`thinkpad-fanctl`), PolicyKit rules, unit tests, and Plasma 6 tray widget (`org.thinkpad.plasma.fan`). Defaults to firmware EC `auto` (zero writes until switched).
- **[`x270/`](x270/README.md)** — X270-only extras (external `BAT1 <= 30%` alert, BD PROCHOT boot/resume disable, and Intel backlight udev rule).

## Quick Commands

```bash
thinkpad-fanctl status
thinkpad-fanctl status --json
thinkpad-fanctl set-mode quiet       # or balanced, performance, auto
thinkpad-fanctl set-level 3          # 0-7, auto, or disengaged (admin auth)
thinkpad-fanctl auto                 # restore standard EC auto
```

## Uninstall Fan Control

```bash
./thinkpad/fancontrol/scripts/uninstall.sh --user          # remove Plasma tray widget
sudo ./thinkpad/fancontrol/scripts/uninstall.sh --all      # remove widget + daemon & restore EC auto
sudo ./thinkpad/fancontrol/scripts/uninstall.sh --all --purge  # also remove /etc & /var/lib state
```

*(Also cleans up the legacy `org.thinkpad.plasma.t480fan` plasmoid and `/usr/local/share/doc/thinkpad-t480-fancontrol` directory if present.)*

## T480 Hardware Check Notes

Verify Thunderbolt 3 NVM firmware is `>= 20` (avoids the older flash wear-out bug) and manual authorization is active:

```bash
cat /sys/bus/thunderbolt/devices/0-0/nvm_version
cat /sys/bus/thunderbolt/devices/domain0/security
```
