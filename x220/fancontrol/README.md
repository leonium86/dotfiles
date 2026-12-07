# ThinkPad X220 Safe Fan Control & Fedora KDE Plasma Integration

Safe, lightweight fan control daemon (`systemd` + D-Bus + PolicyKit) and native KDE Plasma 6 tray integration built for a **Lenovo ThinkPad X220** running **Fedora Linux 45 (KDE Plasma 6.8.4)**.

## Environment Findings on This Machine

Inspected directly before implementation:

- **Kernel:** `7.3.7-300.fc45.x86_64` (`Fedora Linux 45 KDE Plasma Desktop Edition`)
- **KDE Plasma:** `plasmashell 6.8.4` (`powerdevil-6.8.4-1.fc45.x86_64`)
- **Power Profiles:** `tuned-ppd` exposes `net.hadess.PowerProfiles` (`power-saver`, `balanced`, `performance`)
- **ThinkPad ACPI:** `thinkpad_acpi` is loaded and `/proc/acpi/ibm/fan` is present, with `/sys/module/thinkpad_acpi/parameters/fan_control` initially set to `N` (read-only until `options thinkpad_acpi fan_control=1` is loaded).
- **Hardware Sensors (`hwmon`):**
  - `coretemp`: `Package id 0`, `Core 0`, `Core 1`
  - `acpitz`: `temp1_input` (ACPI/chassis thermal zone)
  - `thinkpad`: `fan1_input` (live RPM)
  - Note: `/proc/acpi/ibm/thermal` is not present on this kernel/EC, so all temperature polling uses dynamic `/sys/class/hwmon/hwmon*` discovery by sensor `name`.
- **Plasma 6.8.4 Battery Plasmoid Architecture:**
  - In Plasma 6.8.4, `org.kde.plasma.battery` is compiled into `/usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.battery.so` with AOT-compiled QML embedded inside Qt resources (`:/qt/qml/plasma/applet/org/kde/plasma/battery/`). Plain QML files placed in `~/.local/share/plasma/plasmoids/org.kde.plasma.battery/` do **not** override a compiled C++ plugin.
  - However, PowerDevil/Plasma exports its underlying C++ QML modules publicly:
    - `/usr/lib64/qt6/qml/org/kde/plasma/private/battery/libbatterycontrolplugin.so` (`BatteryControlModel`)
    - `/usr/lib64/qt6/qml/org/kde/plasma/private/batterymonitor/libbatterymonitorplugin.so` (`PowerProfilesControl`, `InhibitionControl`)
  - Therefore, this project ships two clean user-space KPackage widgets in `~/.local/share/plasma/plasmoids/` without touching `/usr/lib64` RPM files:
    1. **`org.thinkpad.plasma.batteryfan`** *(recommended)*: Unified System Tray widget using KDE's native `BatteryControlModel`, `PowerProfilesControl`, and `InhibitionControl` with ThinkPad X220 fan controls and live RPM/temperature readouts placed right alongside the Power Profile selector.
    2. **`org.thinkpad.plasma.fancompanion`**: Standalone compact tray widget if you prefer leaving the built-in Power & Battery widget active and placing ThinkPad Fan beside it.

## Project Layout

```text
thinkpad-x220-fancontrol/
├── thinkpad_fancontrol/
│   ├── config.py          # Curves, hysteresis, emergency thermal ceiling, state persistence
│   ├── sensors.py         # Dynamic hwmon discovery + /proc/acpi/ibm/fan reader/writer
│   ├── polkit.py          # Non-blocking PolicyKit D-Bus CheckAuthorization
│   ├── daemon.py          # Systemd/GLib daemon + org.thinkpad.FanControl D-Bus service
│   └── cli.py             # thinkpad-fanctl CLI and QML JSON bridge
├── system/
│   ├── config/config.json
│   ├── dbus-1/system.d/org.thinkpad.FanControl.conf
│   ├── modprobe.d/thinkpad_acpi.conf
│   ├── polkit-1/actions/org.thinkpad.FanControl.policy
│   └── systemd/thinkpad-fancontrol.service
├── plasma/
│   ├── org.thinkpad.plasma.batteryfan/
│   └── org.thinkpad.plasma.fancompanion/
├── scripts/
│   ├── install-user.sh
│   ├── install-system.sh
│   └── uninstall.sh
└── tests/
    └── test_fancontrol.py
```

## Safety Guarantees

1. **Emergency High-Temperature Fallback (`>= 80°C`):** Regardless of mode (including `manual` or `disengaged`), if CPU/Package/ACPI temperature reaches `80.0°C`, the daemon immediately writes `level auto` to `/proc/acpi/ibm/fan` and holds EC `auto` control until temperature drops to `<= 73.0°C`.
2. **Shutdown & Crash Recovery:** Both Python `SIGTERM`/`SIGINT`/`finally` cleanup AND systemd `ExecStopPost=` restore `level auto` on `/proc/acpi/ibm/fan` even if the daemon crashes or receives `SIGKILL`.
3. **Sensor Failure Failsafe:** If temperature sensors fail to read for 3 consecutive polls, the daemon restores `level auto`.
4. **Boot Safety:** By default (`restore_manual_on_boot: false`), manual fan overrides are not persisted across reboots; the daemon starts in `follow-power-profile` (or your configured curve).
5. **Least-Privilege Architecture:** Plasma QML runs unprivileged as your user and communicates via `thinkpad-fanctl` over system D-Bus (`org.thinkpad.FanControl`). Mutating methods (`SetMode`, `SetManualLevel`, `RestoreAuto`) are authorized via PolicyKit (`allow_any=no`, `allow_inactive=no`, `allow_active=yes` for modes/levels `0`–`7`, and `auth_admin_keep` for `disengaged`).

## Installation

### 1. Install Plasma Widgets (No `sudo` Required)

```bash
./scripts/install-user.sh
```

Then reload Plasma Shell so the System Tray picks up the widgets:

```bash
systemctl --user restart plasma-plasmashell.service
# (or: plasmashell --replace &, or log out and log back in)
```

Right-click the System Tray -> **Configure System Tray...** -> **Entries**:
- **Unified experience:** Set **Power, Battery & ThinkPad Fan** to **Always shown** (and optionally set **Power and Battery** to **Disabled**).
- **Companion widget:** Set **ThinkPad X220 Fan Monitor** to **Always shown**.

### 2. Install System Daemon, PolicyKit, D-Bus & Kernel Config (Requires `sudo`)

```bash
sudo ./scripts/install-system.sh
```

This installs:
- `/usr/local/lib/thinkpad-fancontrol/`
- `/usr/local/bin/thinkpad-fand`, `/usr/local/bin/thinkpad-fanctl`
- `/etc/modprobe.d/thinkpad_acpi.conf` (`options thinkpad_acpi fan_control=1`)
- `/etc/thinkpad-fancontrol/config.json`
- `/etc/dbus-1/system.d/org.thinkpad.FanControl.conf`
- `/usr/share/polkit-1/actions/org.thinkpad.FanControl.policy`
- `/etc/systemd/system/thinkpad-fancontrol.service`

### 3. Activate `thinkpad_acpi fan_control=1`

If `/sys/module/thinkpad_acpi/parameters/fan_control` currently reads `N`:

```bash
sudo modprobe -r thinkpad_acpi && sudo modprobe thinkpad_acpi
sudo systemctl restart thinkpad-fancontrol.service
```

*(If `thinkpad_acpi` refuses to unload while audio/rfkill is active, reboot once so `/etc/modprobe.d/thinkpad_acpi.conf` takes effect cleanly.)*

## Verification Commands

```bash
# Check kernel parameter
cat /sys/module/thinkpad_acpi/parameters/fan_control   # Expect: Y

# Check daemon status & sensors
sudo systemctl status thinkpad-fancontrol.service
thinkpad-fanctl status
thinkpad-fanctl status --json

# Test mode switching (follows KDE Power Profile / tuned-ppd)
thinkpad-fanctl set-mode quiet
thinkpad-fanctl set-mode follow-power-profile
thinkpad-fanctl auto
```

## Uninstallation

```bash
./scripts/uninstall.sh --user          # Remove Plasma widgets
sudo ./scripts/uninstall.sh --all      # Remove widgets + daemon (restores EC auto)
sudo ./scripts/uninstall.sh --all --purge  # Also remove /etc/thinkpad-fancontrol & state
```
