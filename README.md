# Leonium's Dotfiles

Cross-distro Linux setup featuring selectable **Hololive VTuber** terminal/dev color themes (**Kitty + Fish + Starship + Fastfetch + bat + btop + tmux + Yazi + git-delta + Lazygit + Nano + Git + GitHub CLI + JetBrainsMono Nerd Font**), credential-free **Google Drive (`rclone`)** integration, **LibreOffice** styled after **Microsoft 365 Dark** with Office defaults, optional **KDE Plasma 6** preferences (with Windows 11 shortcuts), and shared **ThinkPad** hardware tooling built around the **T480** baseline (shared with the **X270**).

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

### ThinkPad T480 (Fedora KDE + Shared Fan Control)

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh --with-kde --with-fancontrol
```

*(`--with-t480` is kept as an alias for `--with-fancontrol`.)*

### ThinkPad X270 (Shared Fan Control + X270 Extras)

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh --with-kde --with-x270
```

---

## Installer Flags

| Flag | Description |
| :--- | :--- |
| `--with-kde` | Also run [`kde/setup-kde.sh`](kde/README.md) (KDE Plasma 6 theme, KWin, shortcuts, plasmoids, wallpapers & [InputActions](kde/README.md#windows-11-touchpad-gestures-inputactions) touchpad gestures) |
| `--no-inputactions` | Skip building & installing the InputActions KWin plugin when using `--with-kde` |
| `--with-inputactions` | Backwards-compatible alias for `--with-kde` (InputActions is now included by default) |
| `--with-fancontrol` | Also run [`thinkpad/fancontrol/setup-fancontrol.sh`](thinkpad/fancontrol/README.md) (daemon, CLI & Plasma tray widget; EC `auto` default). Alias: `--with-t480` |
| `--with-x270` | Also run [`thinkpad/x270/setup-x270.sh`](thinkpad/x270/README.md) (shared fan control + X270 battery monitor, BD PROCHOT fix, backlight rule) |
| `--links-only` | Only symlink configs (skips packages, font, Google Drive, LibreOffice, and `chsh`) |
| `--no-packages` | Skip package manager installs |
| `--no-font` | Skip downloading JetBrainsMono Nerd Font |
| `--no-gdrive` | Skip Google Drive `rclone` mount & bookmark setup |
| `--no-libreoffice` | Skip LibreOffice Microsoft 365 Dark theme & defaults |
| `--theme <name>` | Pick a Hololive VTuber theme non-interactively (`fauna`, `suisei`, `gura`, `calli`, `ina`, `miko`, `pekora`, `kronii`) |
| `--no-theme` | Skip the interactive Hololive VTuber theme selection prompt |
| `--no-shell` | Skip changing default login shell to `fish` |
| `--dry-run` | Preview all actions without modifying anything |
| `-h`, `--help` | Show usage help |

> Existing files at target paths are automatically backed up with a `.bak.<timestamp>` suffix before symlinking or replacing.

---

## Repository Layout

```text
dotfiles/
├── install.sh                 # Main cross-distro installer
├── kitty/kitty.conf           # Kitty terminal config (font, transparency, cursor trail, tabs)
├── fish/config.fish           # Fish shell config (Pine & Teal colors, fzf, aliases, hooks)
├── starship/starship.toml     # Starship prompt config
├── fastfetch/config.jsonc     # Fastfetch compact greeting & battery module
├── bat/config                 # bat pager theme (`ansi`) & italic text
├── btop/                      # btop config (themed via `hololive-active.theme`)
├── git/gitconfig              # Portable Git defaults (`~/.gitconfig.local` for identity)
├── gh/config.yml              # Portable GitHub CLI defaults (no tokens)
├── tmux/tmux.conf             # tmux config (splits, mouse, Wayland/X11 clipboard, theme hook)
├── yazi/yazi.toml             # Yazi terminal file manager config
├── themes/                    # Interactive Hololive VTuber theme switcher & palettes (see themes/README.md)
├── nano/nanorc                # Nano editor config (line numbers, syntax, 4-space tabs)
├── gdrive/                    # Credential-free Google Drive rclone setup (see gdrive/README.md)
├── libreoffice/               # Microsoft 365 Dark theme, Office defaults & Drive fixes (see libreoffice/README.md)
├── kde/                       # Optional KDE Plasma 6 preferences (see kde/README.md)
└── thinkpad/                  # Optional ThinkPad tooling (see thinkpad/README.md)
    ├── fancontrol/            # Shared fan control daemon, CLI & Plasma 6 tray widget
    └── x270/                  # X270-specific extras (battery monitor, BD PROCHOT, backlight)
```

---

## Core Symlinked Configs

All configs include inline `# Toggle:` comments for quick adjustments.

| Component | Source | Target | Notes |
| :--- | :--- | :--- | :--- |
| **Kitty** | `kitty/kitty.conf` | `~/.config/kitty/kitty.conf` | Reload live with `Ctrl+Shift+F5` |
| **Fish** | `fish/config.fish` | `~/.config/fish/config.fish` | Reload live with `reload` |
| **Starship** | `starship/starship.toml` | `~/.config/starship.toml` | Prompt symbols, git & language status |
| **Fastfetch** | `fastfetch/config.jsonc` | `~/.config/fastfetch/config.jsonc` | Compact system & battery card |
| **bat** | `bat/config` | `~/.config/bat/config` | Uses Kitty's ANSI palette |
| **btop** | `btop/btop.conf` | `~/.config/btop/btop.conf` | Uses active Hololive VTuber theme (`hololive-active.theme`), auto battery detection |
| **Nano** | `nano/nanorc` | `~/.config/nano/nanorc` | Syntax highlighting, line numbers, 4-space tabs |
| **Git** | `git/gitconfig` | `~/.config/git/config` | Put identity (`user.name`/`user.email`) in `~/.gitconfig.local`; includes themed `delta` config |
| **GitHub CLI** | `gh/config.yml` | `~/.config/gh/config.yml` | Portable defaults (HTTPS, `bat` pager, no tokens) |
| **tmux** | `tmux/tmux.conf` | `~/.config/tmux/tmux.conf` | `Prefix+\|`/`-` splits, `Alt+Arrows`, `wl-copy`, Fish shell |
| **Yazi** | `yazi/yazi.toml` | `~/.config/yazi/yazi.toml` | Terminal file manager (`y` wrapper in Fish cds on exit) |

**Core packages installed by `install.sh`:** `kitty`, `fish`, `git`, `curl`, `unzip`, `fontconfig`, `bat`, `btop`, `fastfetch`, `fzf`, `eza`, `zoxide`, `starship`, `rclone`, `fuse3`, `tmux`, `ripgrep`, `fd`, `jq`, `git-delta` (plus `lazygit` & `yazi` when available in your distro repos), plus **JetBrainsMono Nerd Font** in `~/.local/share/fonts/JetBrainsMonoNerdFont/`.

---

## Module Guides

- **[Hololive VTuber Themes (`themes/`)](themes/README.md)** — interactive color palette switcher covering Kitty, Fish, Starship, btop, tmux, git-delta, Yazi, Lazygit, and KDE desktop/lock/login screen wallpapers. *(Prompts during `./install.sh`; switch anytime with `theme`.)*
- **[Google Drive (`gdrive/`)](gdrive/README.md)** — `rclone` mount (`~/GoogleDrive`), OAuth login, Nautilus/Dolphin bookmarks, and LibreOffice Drive notes. *(On by default; skip with `--no-gdrive`.)*
- **[LibreOffice (`libreoffice/`)](libreoffice/README.md)** — custom `Microsoft 365 Dark` theme, Tabbed Ribbon, `.docx`/`.xlsx`/`.pptx` defaults, `Calibri` (`Carlito`), `Excel A1` syntax, and Drive lock/temp fixes. *(On by default; skip with `--no-libreoffice`.)*
- **[KDE Plasma 6 (`kde/`)](kde/README.md)** — Fedora Dark look & feel, KWin tiling, shortcuts, custom plasmoids, wallpapers, and `--save` snapshotting. *(Opt-in via `--with-kde`.)*
- **[ThinkPad Tooling (`thinkpad/`)](thinkpad/README.md)** — shared safe fan control daemon/CLI/widget ([`fancontrol/`](thinkpad/fancontrol/README.md)) and X270 hardware extras ([`x270/`](thinkpad/x270/README.md)). *(Opt-in via `--with-fancontrol` or `--with-x270`.)*
