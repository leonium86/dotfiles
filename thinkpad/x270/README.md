# ThinkPad X270 Extras (`thinkpad/x270/`)

Model-specific hardware extras for the **ThinkPad X270**. Pairs with the shared [`thinkpad/fancontrol/`](../fancontrol/README.md) daemon and Plasma 6 tray widget (T480 baseline).

## Usage

```bash
./install.sh --with-kde --with-x270        # Full X270 setup (KDE + shared fancontrol + extras)
./thinkpad/x270/setup-x270.sh              # Shared fancontrol + X270 extras
./thinkpad/x270/setup-x270.sh --extras-only  # Only battery monitor, BD PROCHOT & backlight rule
./thinkpad/x270/setup-x270.sh --no-packages  # Skip package installs in fancontrol setup
./thinkpad/x270/setup-x270.sh --dry-run    # Preview actions without making changes
./thinkpad/x270/setup-x270.sh --help       # Show usage help
```

## What's Included

| Directory | Installed To | Purpose |
| :--- | :--- | :--- |
| `battery-monitor/` | `~/bin/check-external-battery.sh`, `~/.config/systemd/user/check-external-battery.service` | User systemd service watching external `BAT1` and alerting when discharging at `<= 30%` |
| `bdprochot/` | `/usr/local/bin/bdprochot`, `/etc/systemd/system/disable-bdprochot.service`, `/usr/lib/systemd/system-sleep/disable-bdprochot.sh` | Disables `BD PROCHOT` immediately, on boot, and after suspend/resume to prevent false CPU throttling (requires `sudo`) |
| `udev/99-backlight.rules` | `/etc/udev/rules.d/99-backlight.rules` | Sets `ENV{ID_BACKLIGHT_CLAMP}="100%"` for Intel backlight devices and reloads udev rules (requires `sudo`) |

## Useful Commands

```bash
systemctl --user status check-external-battery.service
systemctl status disable-bdprochot.service
sudo /usr/local/bin/bdprochot status   # status (default), off/disable, on/enable
```
