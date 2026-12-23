# Dotfiles — Leonium's Personal Dotfiles

Standardized Linux setup (**Kitty + Fish + Starship + Fastfetch + bat + btop + Nano + Git + JetBrainsMono Nerd Font**), credential-free **Google Drive (`rclone`)** integration for Nautilus & Dolphin, **LibreOffice** configured with a **Microsoft 365 Dark** theme & Office defaults, optional **KDE Plasma 6** preferences, and shared **ThinkPad** hardware tooling built around the **T480** baseline (also shared with the **X270**).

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

### Standard T480 Setup (Fedora KDE + ThinkPad Fan Control)

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh --with-kde --with-fancontrol
```

*(`--with-t480` is kept as an alias for `--with-fancontrol`.)*

### ThinkPad X270 Setup (Shared T480 Standard + X270 Extras)

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh --with-kde --with-x270
```

`--with-x270` installs the shared `thinkpad/fancontrol/` daemon & Plasma tray widget **plus** X270-specific extras (external battery cutoff alert, BD PROCHOT fix, backlight udev rule).

---

## Installer Flags

| Flag | Description |
| :--- | :--- |
| `--with-kde` | Also run `kde/setup-kde.sh` (KDE Plasma theme, KWin, shortcuts, plasmoids, wallpapers) |
| `--with-fancontrol` | Also run `thinkpad/fancontrol/setup-fancontrol.sh` (shared ThinkPad fan control daemon, QML D-Bus plugin & tray widget; EC `auto` default). Alias: `--with-t480` |
| `--with-x270` | Also run `thinkpad/x270/setup-x270.sh` (shared fan control + X270 battery monitor, BD PROCHOT fix, backlight udev rule) |
| `--links-only` | Only symlink configs (skips packages, font, Google Drive setup, and `chsh`) |
| `--no-packages` | Skip package manager installs |
| `--no-font` | Skip downloading JetBrainsMono Nerd Font |
| `--no-gdrive` | Skip Google Drive `rclone` mount & bookmark setup |
| `--no-libreoffice` | Skip LibreOffice Microsoft 365 Dark theme & defaults |
| `--no-shell` | Skip changing default login shell to `fish` |
| `--dry-run` | Preview all actions without modifying anything |
| `-h`, `--help` | Show usage help |

> Existing config files at target paths are automatically backed up with a `.bak.<timestamp>` suffix before symlinking.

---

## Repository Structure

```text
dotfiles/
├── install.sh                       # Main cross-distro installer
├── kitty/kitty.conf                 # Standard Kitty terminal config (font, transparency, cursor trail, tabs)
├── fish/config.fish                 # Standard Fish shell config (Pine & Teal colors, fzf, aliases, hooks)
├── starship/starship.toml           # Standard Starship prompt config
├── fastfetch/config.jsonc           # Standard Fastfetch compact greeting & battery module
├── bat/config                       # Standard bat pager theme (`ansi`) & italic text
├── btop/
│   ├── btop.conf                    # Standard btop settings (`selected_battery = "Auto"`)
│   └── themes/pine-teal.theme       # Custom Deep Pine & Luminous Teal btop theme
├── git/gitconfig                    # Standard portable Git defaults (`~/.gitconfig.local` for identity)
├── nano/nanorc                      # Standard Nano editor config (line numbers, syntax, 4-space tabs)
├── gdrive/
│   ├── setup-gdrive.sh              # Credential-free Google Drive setup script
│   ├── rclone-gdrive.service        # User systemd mount unit (`gdrive:` -> ~/GoogleDrive)
│   └── rclone-gdrive.path           # Auto-starts service when ~/.config/rclone/rclone.conf appears
├── libreoffice/
│   ├── setup-libreoffice.sh         # Installs LibreOffice, MS-matched fonts, theme & defaults
│   └── theme/                       # Microsoft 365 Dark extension sources (built to .oxt)
├── kde/                             # Optional KDE Plasma 6 preferences (enabled via --with-kde)
│   ├── setup-kde.sh                 # Apply saved KDE configs/assets (or `--save` to snapshot)
│   ├── config/                      # KDE globals, KWin, shortcuts, panel/applets, Dolphin, GTK
│   ├── plasmoids/                   # AndromedaLauncher, netspeedWidget, thermalmonitor
│   └── wallpapers/                  # Desktop and lock screen wallpapers
└── thinkpad/                        # ThinkPad tooling (T480 baseline, shared with X270)
    ├── README.md                    # ThinkPad overview, commands, uninstall & hardware check notes
    ├── fancontrol/                  # Shared safe fan control daemon, CLI & Plasma 6 tray widget
    │   ├── setup-fancontrol.sh      # Cross-distro installer (--daemon-only, --user-only, --no-packages, --dry-run)
    │   ├── thinkpad_fancontrol/     # thinkpad-fand, thinkpad-fanctl & dynamic hwmon discovery
    │   ├── plasma/                  # Qt6 QML D-Bus plugin + org.thinkpad.plasma.fan tray widget
    │   ├── scripts/                 # install-system.sh, install-user.sh, uninstall.sh
    │   ├── system/                  # config.json, systemd, D-Bus, PolicyKit & modprobe configs
    │   └── tests/                   # Unit tests (test_fancontrol.py)
    └── x270/                        # X270-specific extras (kept; pairs with thinkpad/fancontrol/)
        ├── setup-x270.sh            # Runs shared fancontrol + X270 extras (--extras-only to skip fancontrol)
        ├── battery-monitor/         # BAT1 <= 30% safety alert service
        ├── bdprochot/               # BD PROCHOT MSR boot + sleep/wake disable service
        └── udev/99-backlight.rules  # Intel backlight udev rule
```

---

## Included Configs & Symlinks (Standard on All Machines)

All configs include inline `# Toggle:` comments so features can be adjusted easily.

| Component | Source | Symlink Target | Notes |
| :--- | :--- | :--- | :--- |
| **Kitty** | `kitty/kitty.conf` | `~/.config/kitty/kitty.conf` | Reload live with `Ctrl+Shift+F5` |
| **Fish** | `fish/config.fish` | `~/.config/fish/config.fish` | Reload live with `reload` |
| **Starship** | `starship/starship.toml` | `~/.config/starship.toml` | Prompt symbols, git & language status |
| **Fastfetch** | `fastfetch/config.jsonc` | `~/.config/fastfetch/config.jsonc` | Compact system & battery card |
| **bat** | `bat/config` | `~/.config/bat/config` | Uses Kitty's ANSI palette |
| **btop** | `btop/btop.conf` + `pine-teal.theme` | `~/.config/btop/` | Custom `pine-teal` theme, auto battery detection |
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

## LibreOffice (`libreoffice/`, Microsoft 365 Dark & Defaults)

Run automatically by `install.sh` (skip with `--no-libreoffice`, or run `./libreoffice/setup-libreoffice.sh` directly; supports `--no-packages`, `--no-fonts`, `--dry-run`):

- **UI Theme & Layout:** Builds and registers `Microsoft365Dark.oxt` from `libreoffice/theme/`, enables the **Tabbed Ribbon** (`notebookbar.ui`) across Writer/Calc/Impress/Draw, sets **Colibre Dark SVG** icons (with fallback), neutral dark ribbon (`NotebookbarColorTransparency = 255`), and keeps white document/sheet cells.
- **Microsoft Office Defaults:** Default save formats `.docx` (`Office Open XML Text`), `.xlsx` (`Calc Office Open XML`), and `.pptx` (`Impress MS PowerPoint 2007 XML`) with no format warnings; Writer default font `Calibri` (11pt body/list, 14pt heading via `Carlito`); Calc `Excel A1` formula syntax; 5-minute local AutoRecovery and local `.bak` backups.
- **Google Drive (`rclone`) Compatibility:** Disables `.~lock.*#` lock files inside Drive (`UseDocumentOOoLockFile = false`) and writes temporary save files locally (`TempFileNextToLocalFile = false`) to avoid Drive Trash clutter and stuck lock errors. *(Avoid editing the same Drive file simultaneously on two devices, and open native Google Docs in the browser.)*

---

## ThinkPad Tooling (`thinkpad/`, Opt-In)

See [`thinkpad/README.md`](thinkpad/README.md) for full commands, uninstall instructions, and hardware notes.

### Shared Fan Control & Temp Monitor (`thinkpad/fancontrol/`)

Installed via `--with-fancontrol` (alias `--with-t480`) or automatically as part of `--with-x270`:

- **Standard T480 defaults:** `default_mode` is `auto` (EC firmware control; zero writes to `/proc/acpi/ibm/fan` until switched). No `tuned-ppd`/power-profile coupling, sleep-mode, CPU governor, RAPL, undervolt, BD-PROCHOT, or battery-threshold changes.
- **Daemon & CLI:** installs `thinkpad-fand`, `thinkpad-fanctl`, PolicyKit/D-Bus policies, `fan_control=1` modprobe rule, and safety fallbacks (`85°C` → EC `auto`, recovers at `77°C`).
- **Dynamic sensor discovery:** monitors `coretemp`, `pch_*`, `acpitz`, display-only `iwlwifi*`, and `thinkpad` fan RPM across both T480 and X270.
- **Plasma 6 Tray Widget:** builds the Qt6 QML D-Bus plugin (`libthinkpadfanqml.so`) and installs `org.thinkpad.plasma.fan` while leaving KDE's stock Power & Battery widget untouched.

### X270-Specific Extras (`thinkpad/x270/`)

Installed alongside shared fan control via `--with-x270` (or standalone with `./thinkpad/x270/setup-x270.sh --extras-only`):

- **External Battery Safety Cutoff Monitor** (`thinkpad/x270/battery-monitor/`): watches `BAT1` and alerts when on battery at `<= 30%` (uses portable `%h/bin/check-external-battery.sh`).
- **BD PROCHOT Fix** (`thinkpad/x270/bdprochot/`): installs `/usr/local/bin/bdprochot`, boot service, and sleep/resume hook via `sudo` to prevent false CPU throttling.
- **Backlight Udev Rule** (`thinkpad/x270/udev/99-backlight.rules`): installs `/etc/udev/rules.d/99-backlight.rules` (`ID_BACKLIGHT_CLAMP=100%`) and reloads udev rules.

---

## KDE Plasma 6 Preferences (`kde/`, Opt-In)

Installed when passing `--with-kde` (or running `./kde/setup-kde.sh` directly):

- **Appearance & Theme** (`kdeglobals`, `gtk-3.0-settings.ini`, `gtk-4.0-settings.ini`, `xsettingsd.conf`, `gtk-dconf.ini`): Fedora Dark Look & Feel, `AnimationDurationFactor=0`, Kitty set as default KDE terminal (`TerminalApplication=kitty`), and matching dark GTK/`dconf` settings.
- **Window Behavior & Effects** (`kwinrc`): `FocusFollowsMouse` (100ms delay), Dim Inactive effect (strength 50), and custom 3-column tiling layout.
- **Panel, Applets & Plasmoids** (`plasma-org.kde.plasma.desktop-appletsrc`, `plasmashellrc`, `kde/plasmoids/`): Floating bottom panel with `AndromedaLauncher`, `org.kde.netspeedWidget`, and `org.kde.olib.thermalmonitor`.
- **Wallpapers** (`kde/wallpapers/`, `kscreenlockerrc`): Installs desktop (`1361265.png`) and lock screen (`1361267.png`) wallpapers to `~/.local/share/wallpapers/dotfiles/`.
- **Input, Dolphin & Shortcuts** (`kcminputrc`, `dolphinrc`, `kglobalshortcutsrc`, `powermanagementprofilesrc`): Touchpad natural scroll & acceleration, Dolphin menubar hidden, and `Ctrl+Alt+T` shortcut for Kitty.
- **Re-snapshotting future tweaks:** Run `./kde/setup-kde.sh --save` after changing KDE settings, then commit and push.
