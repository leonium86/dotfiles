# ThinkPad Setup (`thinkpad/`)

Shared ThinkPad setup built around the **ThinkPad T480** standard baseline — preserving normal ThinkPad behavior (no `tuned-ppd`/power-profile coupling, no sleep-mode, CPU governor, RAPL, undervolt, or battery-threshold changes).

## Install

### T480 (Standard Baseline)

```bash
./install.sh --with-kde --with-fancontrol   # alias: --with-t480
```

### X270 (Shared T480 Standard + X270 Extras)

```bash
./install.sh --with-kde --with-x270
```

### Standalone Scripts

```bash
./thinkpad/fancontrol/setup-fancontrol.sh                # Full install (daemon + CLI + Plasma 6 tray widget)
./thinkpad/fancontrol/setup-fancontrol.sh --daemon-only  # Daemon + CLI only (skips cmake/Qt6 build deps)
./thinkpad/fancontrol/setup-fancontrol.sh --user-only    # Plasma 6 tray widget only (no sudo)
./thinkpad/fancontrol/setup-fancontrol.sh --no-packages  # Skip package manager installs
./thinkpad/fancontrol/setup-fancontrol.sh --dry-run      # Preview actions without making changes

./thinkpad/x270/setup-x270.sh                            # Shared fancontrol + X270 extras
./thinkpad/x270/setup-x270.sh --extras-only              # X270 extras only (skip fancontrol)
./thinkpad/x270/setup-x270.sh --dry-run                  # Preview actions without making changes
```

## What's Included

- **`fancontrol/`** — Shared safe systemd/D-Bus daemon (`thinkpad-fand`), CLI (`thinkpad-fanctl`), PolicyKit rules, unit tests, and standalone Plasma 6 tray widget (`org.thinkpad.plasma.fan` + Qt6 QML D-Bus plugin).
  - Defaults to **`auto`** (firmware EC control) with **zero writes** to `/proc/acpi/ibm/fan` until you choose a curve or manual level.
  - Emergency fallback at **85°C** (recovers at **77°C**) and sensor-failure failsafe restore EC `auto`.
  - Dynamically discovers `coretemp` (Package + Cores), `pch_*`, `acpitz`, display-only `iwlwifi*`, and `thinkpad` fan RPM.
  - Leaves KDE's stock Power & Battery widget untouched; pairs with `org.kde.olib.thermalmonitor` (installed by `--with-kde`).
- **`x270/`** — X270-only hardware extras (external `BAT1 <= 30%` safety monitor, BD PROCHOT boot/resume disable, and Intel backlight udev rule).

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

Verify your Thunderbolt 3 NVM firmware is `>= 20` (to avoid the older flash wear-out bug) and manual authorization is active:

```bash
cat /sys/bus/thunderbolt/devices/0-0/nvm_version
cat /sys/bus/thunderbolt/devices/domain0/security
```
