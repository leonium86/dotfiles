# ThinkPad T480 Fan Control & Temperature Monitor

Minimal T480 adaptation of the fan control daemon and Plasma 6 tray widget from `leonium86/dotfiles` (`x220/fancontrol`).

## What Is Intentionally Left Out (Standard T480 Behavior Preserved)

To keep your T480 behaving completely normally:
- **Default mode is `auto`** (standard ThinkPad firmware EC control). With `auto` selected, the daemon performs **zero writes** to `/proc/acpi/ibm/fan`—it acts purely as a temperature/RPM monitor until you pick a curve or manual level.
- **No `PowerProfiles` / `tuned-ppd` coupling** (removed `follow-power-profile` mode and service dependency).
- **No Power & Battery applet replacement** (removed `org.thinkpad.plasma.batteryfan`; KDE's built-in Power and Battery widget stays stock).
- **No sleep-mode, CPU governor, RAPL, undervolt, BD-PROCHOT, or battery-threshold changes.**
- The only `login1` hook is a **safety guard** (`PrepareForSleep`): if you switched to a custom curve/manual level, it restores EC `auto` right before suspend so the fan cannot stay pinned while asleep. In standard `auto` mode, it does nothing.

## Sensors Monitored (T480)

- `coretemp`: `Package id 0` + `Core 0–3`
- `pch_skylake`: real PCH temperature
- `acpitz`: ACPI thermal zone
- `iwlwifi_1`: Wi-Fi temperature (display-only; excluded from CPU fan control)
- `thinkpad`: `fan1_input` RPM + `/proc/acpi/ibm/fan` status/level

For temperature-only monitoring in your panel, the `org.kde.olib.thermalmonitor` widget from your dotfiles is already installed and works out of the box.

## T480 Safety Defaults (`/etc/thinkpad-fancontrol/config.json`)

- `default_mode`: `"auto"`
- `restore_manual_on_boot`: `false`
- `emergency_temp_c`: `85.0` (15°C below the i5-8250U's 100°C TjMax) — forces EC `auto` until temp drops to `<= 77.0°C`
- `max_sensor_failures`: `3` — restores EC `auto` on repeated sensor read errors
- `ExecStopPost=` & `SIGTERM`/`SIGINT` cleanup restore EC `auto`
- PolicyKit: `allow_active=yes` for modes & levels `0–7`; `auth_admin_keep` for `disengaged`

## Quick Usage (No Root Needed for Read-Only Monitoring)

```bash
PYTHONPATH=/home/leo/dotfiles/t480/fancontrol python3 -m thinkpad_fancontrol.cli status
```

## Installation

### Option A: Daemon + CLI only (no extra build packages needed)
```bash
cd /home/leo/dotfiles
./t480/setup-t480.sh --daemon-only
```

### Option B: Full install (daemon + CLI + Plasma 6 tray widget)
```bash
cd /home/leo/dotfiles
./t480/setup-t480.sh
```
*(Installs `cmake`, `gcc-c++`, `qt6-qtbase-devel`, `qt6-qtdeclarative-devel` via `dnf` to compile the small QML D-Bus plugin.)*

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
./scripts/uninstall.sh --user        # remove Plasma tray widget
sudo ./scripts/uninstall.sh --all    # remove widget + daemon & restore EC auto
sudo ./scripts/uninstall.sh --all --purge  # also remove /etc & /var/lib state
```
