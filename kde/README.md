# KDE Plasma 6 (`kde/`)

Optional **KDE Plasma 6** desktop preferences, GTK dark theme settings, custom plasmoids, and wallpapers. Enabled via `./install.sh --with-kde`.

## Usage

```bash
./kde/setup-kde.sh            # Apply saved KDE configs, plasmoids & wallpapers
./kde/setup-kde.sh --save     # Snapshot current live KDE settings back into repo
./kde/setup-kde.sh --dry-run  # Preview install actions without making changes
./kde/setup-kde.sh --help     # Show usage help
```

> Existing files at target paths are backed up with a `.bak.<timestamp>` suffix before being replaced. Log out and back in after applying to reload all panel, applet, and shortcut changes.

## What's Included

| Path | Purpose |
| :--- | :--- |
| `setup-kde.sh` | Installs configs/assets (rendering `__WALLPAPER_DIR__` placeholders) or snapshots live settings with `--save` |
| `config/` | `kdeglobals`, `kwinrc`, `dolphinrc`, `plasmashellrc`, `kglobalshortcutsrc`, `kcminputrc`, `kscreenlockerrc`, `plasma-org.kde.plasma.desktop-appletsrc`, `powermanagementprofilesrc`, GTK 3/4, `xsettingsd`, and `gtk-dconf.ini` |
| `plasmoids/` | `AndromedaLauncher`, `org.kde.netspeedWidget`, and `org.kde.olib.thermalmonitor` |
| `wallpapers/` | Desktop (`1361265.png`) and lock screen (`1361267.png`) wallpapers installed to `~/.local/share/wallpapers/dotfiles/` |

## Notable Preferences

- **Appearance:** Fedora Dark Look & Feel, `AnimationDurationFactor=0`, Kitty as default terminal (`TerminalApplication=kitty`), matching dark GTK/`dconf` settings.
- **Window behavior:** `FocusFollowsMouse` (100 ms delay), Dim Inactive effect (strength 50), and custom 3-column tiling layout.
- **Panel & input:** Floating bottom panel with launcher/network/thermal widgets; Dolphin menubar hidden; `Ctrl+Alt+T` opens Kitty; touchpad natural scroll & acceleration applied **in-place** so device-specific hardware IDs remain portable.

## Workflow Note

`./kde/setup-kde.sh --save` automatically skips `org.thinkpad.plasma.*` widgets so the ThinkPad fan widget stays managed solely by [`thinkpad/fancontrol/`](../thinkpad/fancontrol/README.md).
