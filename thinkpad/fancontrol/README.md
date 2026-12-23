# ThinkPad Fan Control & Temperature Monitor (`thinkpad/fancontrol/`)

Shared fan control daemon (`thinkpad-fand`), CLI (`thinkpad-fanctl`), and Plasma 6 tray widget (`org.thinkpad.plasma.fan`) for **ThinkPad T480** (baseline), **ThinkPad X270**, and other compatible ThinkPads exposing `/proc/acpi/ibm/fan`.

## Installation

```bash
./thinkpad/fancontrol/setup-fancontrol.sh                # Full install (deps + Plasma tray widget + daemon)
./thinkpad/fancontrol/setup-fancontrol.sh --daemon-only  # Daemon + CLI only (skips cmake/Qt6 build deps)
./thinkpad/fancontrol/setup-fancontrol.sh --user-only    # Plasma 6 tray widget only (no sudo)
./thinkpad/fancontrol/setup-fancontrol.sh --no-packages  # Skip package manager installs
./thinkpad/fancontrol/setup-fancontrol.sh --dry-run      # Preview actions without making changes
./thinkpad/fancontrol/setup-fancontrol.sh --help         # Show usage help
```

To enable manual/curve fan control without rebooting after install:

```bash
sudo modprobe -r thinkpad_acpi && sudo modprobe thinkpad_acpi
sudo systemctl restart thinkpad-fancontrol.service
```

*(If `thinkpad_acpi` refuses to unload while in use, simply reboot.)*

## Design & Preserved Defaults

- **Default mode is `auto`** (standard firmware EC control) — zero writes to `/proc/acpi/ibm/fan` until you select a curve or manual level.
- **No `PowerProfiles` / `tuned-ppd` coupling** and no sleep-mode, CPU governor, RAPL, undervolt, BD-PROCHOT, or battery-threshold changes.
- **Stock KDE Power & Battery widget untouched**; pairs with `org.kde.olib.thermalmonitor` (installed via `--with-kde`).
- **Suspend safety guard (`PrepareForSleep`):** if a custom curve or manual level is active, restores EC `auto` right before suspend. In standard `auto` mode, it does nothing.

## Sensors & Safety Defaults

Dynamically discovers `coretemp` (`Package id 0` + `Core` sensors), `pch_*`, `acpitz`, display-only `iwlwifi*` (excluded from CPU fan control), and `thinkpad` `fan1_input` RPM.

Defaults in `/etc/thinkpad-fancontrol/config.json`:
- `default_mode`: `"auto"` (`restore_manual_on_boot`: `false`)
- `emergency_temp_c`: `85.0` — forces EC `auto` until temp drops to `<= 77.0°C`
- `max_sensor_failures`: `3` — restores EC `auto` on repeated sensor read errors
- `ExecStopPost=` & `SIGTERM`/`SIGINT` cleanup restore EC `auto`
- PolicyKit: `allow_active=yes` for modes & levels `0–7`; `auth_admin_keep` for `disengaged`

## Commands & Testing

```bash
# Read-only check without installing
PYTHONPATH=~/dotfiles/thinkpad/fancontrol python3 -m thinkpad_fancontrol.cli status

# Unit tests
python3 -m unittest discover -s ~/dotfiles/thinkpad/fancontrol/tests -v

# Installed CLI
thinkpad-fanctl status
thinkpad-fanctl status --json
thinkpad-fanctl set-mode quiet       # or balanced, performance, auto
thinkpad-fanctl set-level 3          # 0-7, auto, or disengaged
thinkpad-fanctl auto                 # restore standard EC auto
```

## Uninstall

```bash
./thinkpad/fancontrol/scripts/uninstall.sh --user          # remove Plasma tray widget
sudo ./thinkpad/fancontrol/scripts/uninstall.sh --all      # remove widget + daemon & restore EC auto
sudo ./thinkpad/fancontrol/scripts/uninstall.sh --all --purge  # also remove /etc & /var/lib state
```
