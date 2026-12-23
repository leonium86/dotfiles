# ThinkPad T480 Setup (`t480/`)

Minimal, opt-in setup for the Lenovo ThinkPad T480 designed to keep **standard T480 behavior intact** (no `tuned-ppd`/power-profile coupling, no sleep-mode, CPU governor, RAPL, undervolt, BD-PROCHOT, or battery-threshold changes).

Installed via:

```bash
./install.sh --with-kde --with-t480
```

Or standalone:

```bash
./t480/setup-t480.sh                # Full install (daemon + CLI + Plasma 6 tray widget)
./t480/setup-t480.sh --daemon-only  # Daemon + CLI only (skips cmake/Qt6 build deps)
./t480/setup-t480.sh --user-only    # Plasma 6 tray widget only (no sudo)
./t480/setup-t480.sh --no-packages  # Skip package manager installs
./t480/setup-t480.sh --dry-run      # Preview actions without making changes
```

## What's Included

- **`fancontrol/`** — Safe systemd/D-Bus daemon (`thinkpad-fand`), CLI (`thinkpad-fanctl`), PolicyKit rules, unit tests, and standalone Plasma 6 tray widget (`org.thinkpad.plasma.t480fan` + Qt6 QML D-Bus plugin).
  - Defaults to **`auto`** (firmware EC control) with **zero writes** to `/proc/acpi/ibm/fan` until you choose a curve or manual level.
  - Emergency fallback at **85°C** (recovers at **77°C**) and sensor-failure failsafe restore EC `auto`.
  - Monitors `coretemp` (Package + Cores 0–3), `pch_skylake`, `acpitz`, display-only `iwlwifi_1`, and `thinkpad` fan RPM.
  - Leaves KDE's stock Power & Battery widget untouched; pairs with `org.kde.olib.thermalmonitor` (installed by `--with-kde`).

## Quick Commands

```bash
thinkpad-fanctl status
thinkpad-fanctl status --json
thinkpad-fanctl set-mode quiet       # or balanced, performance, auto
thinkpad-fanctl set-level 3          # 0-7, auto, or disengaged (admin auth)
thinkpad-fanctl auto                 # restore standard EC auto
```

## Uninstall

```bash
./t480/fancontrol/scripts/uninstall.sh --user          # remove Plasma tray widget
sudo ./t480/fancontrol/scripts/uninstall.sh --all      # remove widget + daemon & restore EC auto
sudo ./t480/fancontrol/scripts/uninstall.sh --all --purge  # also remove /etc & /var/lib state
```

## T480 Hardware Check Notes

Verify your Thunderbolt 3 NVM firmware is `>= 20` (to avoid the older flash wear-out bug) and manual authorization is active:

```bash
cat /sys/bus/thunderbolt/devices/0-0/nvm_version
cat /sys/bus/thunderbolt/devices/domain0/security
```
