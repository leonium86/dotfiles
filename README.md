# Dotfiles — Leonium's Personal dotfiles

Portable Linux terminal rice (**Kitty + Fish + Starship + Fastfetch + bat + btop + JetBrainsMono Nerd Font**), credential-free **Google Drive (`rclone`)** integration for Nautilus & Dolphin, and optional **ThinkPad X220 / X270 / T480** hardware scripts.

Supports **Fedora (`dnf`)**, **Arch (`pacman`)**, **Ubuntu/Debian (`apt`)**, and **openSUSE (`zypper`)**.

---

## Quick Start

### Standard Install (Any Linux Machine)

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
```

Or via `curl` (before `git` is installed):

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/leonium86/dotfiles/main/install.sh)"
```

### Fedora KDE + ThinkPad X220 Install

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh --with-kde --with-x220
```

### Fedora KDE + ThinkPad X270 Install

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh --with-kde --with-x270
```

### Fedora KDE + ThinkPad T480 Install

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh --with-kde --with-t480
```

---

## Installer Flags

| Flag | Description |
| :--- | :--- |
| `--with-kde` | Also run `kde/setup-kde.sh` (KDE Plasma theme, KWin, shortcuts, plasmoids, wallpapers) |
| `--with-x220` | Also run `x220/setup-x220.sh` (ThinkPad X220 safe fan control daemon, QML D-Bus plugin & Plasma widgets) |
| `--with-x270` | Also run `x270/setup-x270.sh` (battery monitor, BD PROCHOT fix, backlight udev rule) |
| `--with-t480` | Also run `t480/setup-t480.sh` (ThinkPad T480 safe fan control daemon, QML D-Bus plugin & tray widget; EC `auto` default) |
| `--links-only` | Only symlink configs (skips packages, font, Google Drive setup, and `chsh`) |
| `--no-packages` | Skip package manager installs |
| `--no-font` | Skip downloading JetBrainsMono Nerd Font |
| `--no-gdrive` | Skip Google Drive `rclone` mount & bookmark setup |
| `--no-shell` | Skip changing default login shell to `fish` |
| `--dry-run` | Preview all actions without modifying anything |
| `-h`, `--help` | Show usage help |

> Existing config files at target paths are automatically backed up with a `.bak.<timestamp>` suffix before symlinking.

---

## Repository Structure

```text
dotfiles/
├── install.sh                       # Main cross-distro installer
├── kitty/kitty.conf                 # Kitty terminal config (font, transparency, cursor trail, tabs)
├── fish/config.fish                 # Fish shell config (Pine & Teal colors, fzf, aliases, hooks)
├── starship/starship.toml           # Starship prompt config
├── fastfetch/config.jsonc           # Fastfetch compact greeting & battery module
├── bat/config                       # bat pager theme (`ansi`) & italic text
├── btop/
│   ├── btop.conf                    # btop settings
│   └── themes/pine-teal.theme       # Custom Deep Pine & Luminous Teal btop theme
├── git/gitconfig                    # Portable Git defaults (`~/.gitconfig.local` for identity)
├── nano/nanorc                      # Nano editor config (line numbers, syntax, 4-space tabs)
├── gdrive/
│   ├── setup-gdrive.sh              # Credential-free Google Drive setup script
│   ├── rclone-gdrive.service        # User systemd mount unit (`gdrive:` -> ~/GoogleDrive)
│   └── rclone-gdrive.path           # Auto-starts service when ~/.config/rclone/rclone.conf appears
├── kde/                             # Optional KDE Plasma 6 preferences (enabled via --with-kde)
│   ├── setup-kde.sh                 # Apply saved KDE configs/assets (or `--save` to snapshot)
│   ├── config/                      # KDE globals, KWin, shortcuts, panel/applets, Dolphin, GTK
│   ├── plasmoids/                   # AndromedaLauncher, netspeedWidget, thermalmonitor
│   └── wallpapers/                  # Desktop and lock screen wallpapers
├── x220/                            # Optional ThinkPad X220 fan control (enabled via --with-x220)
│   ├── setup-x220.sh                # X220 deps, Qt6 QML D-Bus plugin, Plasma widgets & daemon installer
│   └── fancontrol/                  # thinkpad-fand, thinkpad-fanctl, Plasma widgets, RPM spec & tests
├── x270/                            # Optional ThinkPad X270 scripts (enabled via --with-x270)
│   ├── setup-x270.sh                # X270 extras installer
│   ├── battery-monitor/             # BAT1 <= 30% safety alert service
│   ├── bdprochot/                   # BD PROCHOT MSR boot + sleep/wake disable service
│   └── udev/99-backlight.rules      # Intel backlight udev rule
└── t480/                            # Optional ThinkPad T480 fan control & temp monitor (--with-t480)
    ├── README.md                    # T480 commands, uninstall & Thunderbolt NVM check notes
    ├── setup-t480.sh                # Cross-distro T480 deps, QML plugin, tray widget & daemon installer
    └── fancontrol/                  # thinkpad-fand, thinkpad-fanctl, Plasma tray widget & unit tests
```

---

## Included Configs & Symlinks

All configs include inline `# Toggle:` comments so features can be adjusted easily.

| Component | Source | Symlink Target | Notes |
| :--- | :--- | :--- | :--- |
| **Kitty** | `kitty/kitty.conf` | `~/.config/kitty/kitty.conf` | Reload live with `Ctrl+Shift+F5` |
| **Fish** | `fish/config.fish` | `~/.config/fish/config.fish` | Reload live with `reload` |
| **Starship** | `starship/starship.toml` | `~/.config/starship.toml` | Prompt symbols, git & language status |
| **Fastfetch** | `fastfetch/config.jsonc` | `~/.config/fastfetch/config.jsonc` | Compact system & battery card |
| **bat** | `bat/config` | `~/.config/bat/config` | Uses Kitty's ANSI palette |
| **btop** | `btop/btop.conf` + `pine-teal.theme` | `~/.config/btop/` | Custom `pine-teal` theme |
| **Nano** | `nano/nanorc` | `~/.config/nano/nanorc` | Syntax highlighting, line numbers, 4-space tabs |
| **Git** | `git/gitconfig` | `~/.config/git/config` | Portable defaults; put identity in `~/.gitconfig.local` |

**Packages installed by `install.sh`:** `kitty`, `fish`, `git`, `curl`, `unzip`, `fontconfig`, `bat`, `btop`, `fastfetch`, `fzf`, `eza`, `zoxide`, `starship`, `rclone`, `fuse3`, plus **JetBrainsMono Nerd Font** into `~/.local/share/fonts/JetBrainsMonoNerdFont/`.

---

## Google Drive (`gdrive/`, Credential-Free)

No OAuth tokens or secrets are stored in this repository. Instead, `gdrive/setup-gdrive.sh` configures everything around your own `rclone` login:

1. **Systemd user units** (`~/.config/systemd/user/`):
   - `rclone-gdrive.service` mounts `gdrive:` at `~/GoogleDrive` using `--vfs-cache-mode full` (5G max cache, 24h max age, `--dir-cache-time 24h --poll-interval 15s`) and stops cleanly via `fusermount3`/`fusermount`. Uses `ConditionPathExists=%h/.config/rclone/rclone.conf` so it never crash-loops before you log in.
   - `rclone-gdrive.path` watches `~/.config/rclone/rclone.conf` and automatically starts `rclone-gdrive.service` as soon as Google auth is completed.
2. **File manager sidebar bookmarks**:
   - **Nautilus / GTK**: appends `file://$HOME/GoogleDrive Google Drive` to `~/.config/gtk-3.0/bookmarks`.
   - **Dolphin / KDE**: inserts a **Google Drive** (`folder-gdrive`) bookmark into `~/.local/share/user-places.xbel` (when present).

### Signing In

During `install.sh`, you will be prompted to sign in via browser if `gdrive:` is not configured yet. If you skip it (or install non-interactively), connect anytime later with:

```bash
rclone config create gdrive drive scope=drive
```

Once browser authentication finishes, `rclone-gdrive.path` automatically mounts `~/GoogleDrive` and it will appear in Nautilus/Dolphin.

```bash
# Useful status & manual control commands
systemctl --user status rclone-gdrive.service rclone-gdrive.path
systemctl --user restart rclone-gdrive.service
```

> **Tip (performance):** rclone's shared Google Drive `client_id` frequently hits `403 RATE_LIMIT_EXCEEDED` slowdowns. Creating your own Google Cloud Desktop OAuth `client_id`/`client_secret` (see [rclone docs](https://rclone.org/drive/#making-your-own-client-id)) and applying it locally avoids global rate limits—never commit credentials to this repo.

---

## ThinkPad X220 Fan Control (`x220/`, Opt-In)

Only installed when passing `--with-x220` (or running `./x220/setup-x220.sh` directly):

- **Safe Systemd/D-Bus Daemon** (`x220/fancontrol/thinkpad_fancontrol/`):
  - Installs `/usr/local/bin/thinkpad-fand` (`thinkpad-fancontrol.service`), `/usr/local/bin/thinkpad-fanctl`, `/etc/modprobe.d/thinkpad_acpi.conf` (`fan_control=1`), D-Bus (`org.thinkpad.FanControl`), and PolicyKit policies.
  - Dynamically tracks `tuned-ppd` / `PowerProfiles`, handles S3 suspend/resume via `logind` `PrepareForSleep`, supports live config reload (`thinkpad-fanctl reload` / `SIGHUP`), and enforces an emergency `80°C` EC `auto` fallback.
- **Zero-Subprocess KDE Plasma 6 Integration** (`x220/fancontrol/plasma/`):
  - Builds the Qt6 QML D-Bus plugin (`libthinkpadfanqml.so` -> `~/.local/lib64/qt6/qml/org/thinkpad/fancontrol/`) and installs `org.thinkpad.plasma.batteryfan` (unified Battery + Power Profile + Fan tray popup) and `org.thinkpad.plasma.fancompanion`.

---

## ThinkPad X270 Extras (`x270/`, Opt-In)

Only installed when passing `--with-x270` (or running `./x270/setup-x270.sh` directly):

- **External Battery Safety Cutoff Monitor** (`x270/battery-monitor/`):
  - Installs `~/bin/check-external-battery.sh` and `check-external-battery.service` (user systemd service).
  - Watches `BAT1`; when on battery and `BAT1 <= 30%`, plays an alert sound and shows a `kdialog`/`zenity` warning + `notify-send` notification before voltage drops can cause a sudden shutdown.
- **BD PROCHOT Fix** (`x270/bdprochot/`):
  - Installs `/usr/local/bin/bdprochot`, `disable-bdprochot.service` (boot), and `/usr/lib/systemd/system-sleep/disable-bdprochot.sh` (resume from suspend) via `sudo` to prevent false CPU throttling.
- **Backlight Udev Rule** (`x270/udev/99-backlight.rules`):
  - Installs `/etc/udev/rules.d/99-backlight.rules` (`SUBSYSTEM=="backlight", ENV{ID_BACKLIGHT_CLAMP}="100%"`) and reloads udev rules.

---

## ThinkPad T480 Fan Control & Temp Monitor (`t480/`, Opt-In)

Only installed when passing `--with-t480` (or running `./t480/setup-t480.sh` directly). See [`t480/README.md`](t480/README.md) for full commands and hardware notes:

- **Standard T480 defaults:** `default_mode` is `auto` (EC firmware control; zero writes to `/proc/acpi/ibm/fan` until switched). No `tuned-ppd`/power-profile coupling, sleep-mode, CPU governor, RAPL, undervolt, BD-PROCHOT, or battery-threshold changes.
- **Daemon & CLI** (`t480/fancontrol/`): installs `thinkpad-fand`, `thinkpad-fanctl`, PolicyKit/D-Bus policies, `fan_control=1` modprobe rule, and i5-8250U safety fallbacks (`85°C` → EC `auto`, recovers at `77°C`).
- **Plasma 6 Tray Widget:** builds the Qt6 QML D-Bus plugin (`libthinkpadfanqml.so`) and installs `org.thinkpad.plasma.t480fan` while leaving KDE's stock Power & Battery widget untouched.

---

## KDE Plasma 6 Preferences (`kde/`, Opt-In)

Installed when passing `--with-kde` (or running `./kde/setup-kde.sh` directly):

- **Appearance & Theme** (`kdeglobals`, `gtk-3.0-settings.ini`, `gtk-4.0-settings.ini`, `xsettingsd.conf`, `gtk-dconf.ini`): Fedora Dark Look & Feel, `AnimationDurationFactor=0`, Kitty set as default KDE terminal (`TerminalApplication=kitty`), and matching dark GTK/`dconf` settings.
- **Window Behavior & Effects** (`kwinrc`): `FocusFollowsMouse` (100ms delay), Dim Inactive effect (strength 50), and custom 3-column tiling layout.
- **Panel, Applets & Plasmoids** (`plasma-org.kde.plasma.desktop-appletsrc`, `plasmashellrc`, `kde/plasmoids/`): Floating bottom panel with `AndromedaLauncher`, `org.kde.netspeedWidget`, and `org.kde.olib.thermalmonitor`.
- **Wallpapers** (`kde/wallpapers/`, `kscreenlockerrc`): Installs desktop (`1361265.png`) and lock screen (`1361267.png`) wallpapers to `~/.local/share/wallpapers/dotfiles/`.
- **Input, Dolphin & Shortcuts** (`kcminputrc`, `dolphinrc`, `kglobalshortcutsrc`, `powermanagementprofilesrc`): Touchpad natural scroll & acceleration, Dolphin menubar hidden, and `Ctrl+Alt+T` shortcut for Kitty.
- **Re-snapshotting future tweaks:** Run `./kde/setup-kde.sh --save` after changing KDE settings, then commit and push.
