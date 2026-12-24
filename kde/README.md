# KDE Plasma 6 (`kde/`)

Optional **KDE Plasma 6** desktop preferences, GTK dark theme settings, custom plasmoids, KWin scripts, and wallpapers. Enabled via `./install.sh --with-kde`.

## Usage

```bash
./kde/setup-kde.sh                     # Apply saved KDE configs, scripts, plasmoids, wallpapers & InputActions
./kde/setup-kde.sh --no-inputactions   # Skip building & installing the InputActions KWin plugin
./kde/setup-kde.sh --no-packages       # Skip package installs (used with InputActions build)
./kde/setup-kde.sh --save              # Snapshot current live KDE settings back into repo
./kde/setup-kde.sh --dry-run           # Preview install actions without making changes
./kde/setup-kde.sh --help              # Show usage help
```

> Existing files at target paths are backed up with a `.bak.<timestamp>` suffix before being replaced or merged. On live KDE sessions, Windows 11 shortcuts and KWin scripts are applied immediately via D-Bus (`org.kde.KGlobalAccel` / `org.kde.KWin`); log out and back in to reload panel/applet theme changes.

## What's Included

| Path | Purpose |
| :--- | :--- |
| `setup-kde.sh` | Installs assets/configs, safely merges `kwinrc` and `kglobalshortcutsrc` without clobbering machine-specific UUIDs, applies shortcuts live via D-Bus inside KDE, or snapshots live settings with `--save` |
| `config/` | `kdeglobals`, `kwinrc`, `dolphinrc`, `plasmashellrc`, `kglobalshortcutsrc`, `kcminputrc`, `kscreenlockerrc`, `plasma-org.kde.plasma.desktop-appletsrc`, `powermanagementprofilesrc`, GTK 3/4, `xsettingsd`, and `gtk-dconf.ini` |
| `plasmoids/` | `AndromedaLauncher`, `org.kde.netspeedWidget`, and `org.kde.olib.thermalmonitor` |
| `kwin-scripts/` | `win11-window-shortcuts` (smart `Meta+Up`/`Down`/`Shift+Down` snapping and `Meta+Ctrl+D`/`F4` virtual desktops) |
| `inputactions/` | Portable Windows 11-style touchpad gestures (`config.yaml` + state-aware `win11-vertical-swipe` helper installed to `~/.config/inputactions/` and `~/.local/bin/`) |
| `applications/` | `btop.desktop` (`Ctrl+Shift+Esc`) and `kitty.desktop` (`Ctrl+Alt+T`) overrides with `X-KDE-Shortcuts` so KGlobalAccel registers both launchers |
| `wallpapers/themes/` | Optimized WebP desktop (`<id>-desktop.webp`) and lock/login screen (`<id>-lock.webp`) wallpapers for all 8 Hololive VTuber themes, installed to `~/.local/share/wallpapers/dotfiles/themes/` and switched automatically by `themes/apply-theme.sh` (updates Plasma Login via `sudo` when present) |

## Notable Preferences

- **Appearance:** Breeze Dark Look & Feel, `AnimationDurationFactor=0`, Kitty as default terminal (`TerminalApplication=kitty`), matching dark GTK/`dconf` settings.
- **Window behavior:** `FocusFollowsMouse` (800 ms delay), `FocusStealingPreventionLevel=2`, Dim Inactive effect (strength 50), and custom 3-column tiling layout.
- **Panel & input:** Translucent auto-hide floating bottom panel (thickness 34) with launcher/network/thermal widgets; Dolphin menubar hidden; `Ctrl+Alt+T` opens Kitty; touchpad natural scroll, tap-to-click, & acceleration (`1.000`) applied **in-place** so device-specific hardware IDs remain portable.

## Windows 11 Shortcut Parity

| Shortcut | Action |
| :--- | :--- |
| `Meta+Up` | Smart maximize / snap up through quarters (`win11-window-shortcuts`) |
| `Meta+Down` | Smart restore / snap down / minimize (`win11-window-shortcuts`) |
| `Meta+Shift+Up` | Maximize window vertically |
| `Meta+Shift+Down` | Restore vertically maximized window, otherwise minimize |
| `Meta+Left` / `Meta+Right` | Quick tile left / right |
| `Meta+Tab` | Overview / Task View *(also `Meta+W`; `Alt+Tab` stays window switcher)* |
| `Meta+M` | Minimize / restore all windows (`minimizeall` script) |
| `Meta+Z` | Tiles Editor / Snap Layouts *(also `Meta+T`)* |
| `Meta+Ctrl+D` | Create and switch to a new virtual desktop |
| `Meta+Ctrl+F4` | Close current virtual desktop |
| `Meta+R` | KRunner (Run dialog) |
| `Meta+Shift+S` | Spectacle rectangular region snip *(also `Meta+Shift+Print`; region recording moved to `Meta+Shift+R`)* |
| `Ctrl+Shift+Esc` | System Monitor (`btop++` in default terminal) |

## Windows 11 Touchpad Gestures (`inputactions/`)

Powered by [InputActions](https://github.com/InputActions/kwin) (`kwin_gestures` KWin effect on Wayland). `setup-kde.sh` installs the portable `config.yaml` (using `$touchpad` and `$HOME` so it works across laptops) and enables `kwin_gesturesEnabled=true` in `kwinrc`.

| Gesture | Action |
| :--- | :--- |
| **3- or 4-finger swipe up** | Restores windows if on Show Desktop; otherwise opens Overview / Task View (`win11-vertical-swipe`) |
| **3- or 4-finger swipe down** | Closes Overview back to windows if open; otherwise shows Desktop (`win11-vertical-swipe`) |
| **3-finger swipe left / right** | Interactive `Alt+Tab` app switcher |
| **3-finger tap** | KRunner search *(Tap-to-Click enabled by `setup-kde.sh`)* |
| **4-finger swipe left / right** | Next / previous virtual desktop *(natural scroll direction)* |

> Emergency suspend: hold `Backspace + Space + Enter` for 2 seconds. Validate anytime with `inputactions config issues`.

InputActions is **included automatically** with **`./install.sh --with-kde`** and **`./kde/setup-kde.sh`** (use `--no-inputactions` to opt out; `--with-inputactions` is kept as an alias). Supports Fedora (`dnf`), Arch (`pacman`), Debian/Ubuntu (`apt-get`), and openSUSE (`zypper`), builds the latest stable release via the official [InputActions installer](https://github.com/InputActions/installer) (avoiding lagging third-party Copr builds on Plasma 6.8+), and cleans up temporary build files afterwards.

Manual Fedora install (if preferred):

```bash
sudo dnf install git cmake extra-cmake-modules gcc-g++ qt6-qtbase-devel kwin-devel \
  kf6-ki18n-devel kf6-kguiaddons-devel kf6-kcmutils-devel kf6-kconfigwidgets-devel \
  qt6-qtbase qt6-qtdeclarative-devel kf6-kguiaddons kf6-ki18n wayland-devel \
  yaml-cpp yaml-cpp-devel libepoxy-devel libevdev libevdev-devel libdrm-devel \
  cli11-devel layer-shell-qt-devel

curl -fsSL -o /tmp/inputactions-installer.sh https://raw.githubusercontent.com/InputActions/installer/refs/heads/main/install.sh
bash /tmp/inputactions-installer.sh --ctl --kwin --overlay --latest-stable
rm -f /tmp/inputactions-installer.sh
# Optional: reclaim ~38 MB build directory after install
rm -rf ~/.local/share/inputactions-installer
```

Then enable **InputActions** under **System Settings → Desktop Effects** (or run `./kde/setup-kde.sh` and log out/in).

## Workflow Notes

- `kwinrc` and `kglobalshortcutsrc` are **merged** on existing machines so monitor `[Tiling]` UUIDs and `switch-to-activity-<uuid>` entries stay intact.
- `./kde/setup-kde.sh --save` automatically skips `org.thinkpad.plasma.*` widgets so the ThinkPad fan widget stays managed solely by [`thinkpad/fancontrol/`](../thinkpad/fancontrol/README.md).
- `./kde/setup-kde.sh --save` only snapshots `.desktop` files already tracked in `kde/applications/`.
