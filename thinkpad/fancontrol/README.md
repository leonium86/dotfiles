# ThinkPad Fan Control & Temperature Monitor

Shared fan control daemon and Plasma 6 tray widget for **ThinkPad T480** (baseline) and **ThinkPad X270** (and other compatible ThinkPads exposing `/proc/acpi/ibm/fan`).

## What Is Intentionally Left Out (Standard ThinkPad Behavior Preserved)

To keep the system behaving completely normally:
- **Default mode is `auto`** (standard ThinkPad firmware EC control). With `auto` selected, the daemon performs **zero writes** to `/proc/acpi/ibm/fan`—it acts purely as a temperature/RPM monitor until you pick a curve or manual level.
- **No `PowerProfiles` / `tuned-ppd` coupling** (no `follow-power-profile` mode or service dependency).
- **No Power & Battery applet replacement** (KDE's built-in Power and Battery widget stays stock).
- **No sleep-mode, CPU governor, RAPL, undervolt, BD-PROCHOT, or battery-threshold changes.**
- The only `login1` hook is a **safety guard** (`PrepareForSleep`): if you switched to a custom curve/manual level, it restores EC `auto` right before suspend so the fan cannot stay pinned while asleep. In standard `auto` mode, it does nothing.

## Sensors Monitored (Dynamic hwmon Discovery)

- `coretemp`: `Package id 0` + `Core` sensors
- `pch_*`: PCH temperature (e.g. `pch_skylake` on T480 / X270)
- `acpitz`: ACPI thermal zone
- `iwlwifi*`: Wi-Fi temperature (display-only; excluded from CPU fan control)
- `thinkpad`: `fan1_input` RPM + `/proc/acpi/ibm/fan` status/level

For temperature-only monitoring in your panel, the `org.kde.olib.thermalmonitor` widget from your dotfiles works out of the box.

## Safety Defaults (`/etc/thinkpad-fancontrol/config.json`)

- `default_mode`: `"auto"`
- `restore_manual_on_boot`: `false`
- `emergency_temp_c`: `85.0` (15°C below the 100°C TjMax of i5-8250U / Kaby Lake / Skylake mobile CPUs) — forces EC `auto` until temp drops to `<= 77.0°C`
- `max_sensor_failures`: `3` — restores EC `auto` on repeated sensor read errors
- `ExecStopPost=` & `SIGTERM`/`SIGINT` cleanup restore EC `auto`
- PolicyKit: `allow_active=yes` for modes & levels `0–7`; `auth_admin_keep` for `disengaged`

## Quick Usage (No Root Needed for Read-Only Monitoring)

```bash
PYTHONPATH=~/dotfiles/thinkpad/fancontrol python3 -m thinkpad_fancontrol.cli status
```

## Installation

### Option A: Daemon + CLI only (no extra build packages needed)
```bash
cd ~/dotfiles
./thinkpad/fancontrol/setup-fancontrol.sh --daemon-only
```

### Option B: Full install (daemon + CLI + Plasma 6 tray widget)
```bash
cd ~/dotfiles
./thinkpad/fancontrol/setup-fancontrol.sh
```
*(Installs `cmake`, `gcc-c++`, `qt6-qtbase-devel`, `qt6-qtdeclarative-devel` via your distro package manager to compile the small QML D-Bus plugin.)*

To enable manual/curve fan control without rebooting after install:
```bash
sudo modprobe -r thinkpad_acpi && sudo modprobe thinkpad_acpi
sudo systemctl restart thinkpad-fancontrol.service
```

## Commands

```bash
thinkpad-fanctl status
thinkpad-fanctl status --json
thinkpad-fanctl set-mode quiet       # or balanced, performance, auto
thinkpad-fanctl set-level 3          # 0-7, auto, or disengaged
thinkpad-fanctl auto                 # back to standard EC auto
```

## Uninstall

```bash
./thinkpad/fancontrol/scripts/uninstall.sh --user        # remove Plasma tray widget
sudo ./thinkpad/fancontrol/scripts/uninstall.sh --all    # remove widget + daemon & restore EC auto
sudo ./thinkpad/fancontrol/scripts/uninstall.sh --all --purge  # also remove /etc & /var/lib state
```
