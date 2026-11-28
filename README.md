# Dotfiles — Deep Pine & Luminous Teal

Portable setup for **Kitty + Fish + Starship + Fastfetch + bat + btop + JetBrainsMono Nerd Font + Google Drive (rclone)** across Linux distros (Fedora, Arch, Ubuntu/Debian, openSUSE), plus optional ThinkPad X270 hardware/service scripts.

## One-Line Install (on any fresh Linux distro)

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
```

Or via `curl` (before `git` is installed):

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/leonium86/dotfiles/main/install.sh)"
```

On the ThinkPad X270 (also restores battery monitor, BD PROCHOT fix, and backlight rule):

```bash
git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh --with-x270
```

### Google Drive (No Credentials Stored in Git)
`install.sh` installs `rclone`, `fuse3`, the systemd user mount + path watcher (`gdrive/`), and **Google Drive** sidebar bookmarks for both **Nautilus** (`~/.config/gtk-3.0/bookmarks`) and **Dolphin** (`~/.local/share/user-places.xbel`).
- During install you can sign in via browser right away, or skip and run anytime later:
  ```bash
  rclone config create gdrive drive scope=drive
  ```
- As soon as Google auth finishes and `~/.config/rclone/rclone.conf` is written, `rclone-gdrive.path` automatically starts `rclone-gdrive.service` and mounts your drive at `~/GoogleDrive`.

### Installer Flags
- `./install.sh --with-x270` — Also install scripts/services in `x270/`
- `./install.sh --links-only` — Only symlink the configs (skip packages, font, gdrive, and `chsh`)
- `./install.sh --no-packages` — Skip package manager installs
- `./install.sh --no-font` — Skip Nerd Font download
- `./install.sh --no-gdrive` — Skip Google Drive rclone setup
- `./install.sh --no-shell` — Skip changing default login shell to `fish`
- `./install.sh --dry-run` — Preview actions without modifying anything

## Included Configs (with inline toggle comments)
- `kitty/kitty.conf` — Terminal theme, transparency/blur, cursor trail, powerline tab bar
- `fish/config.fish` — Colors, `fzf` theme, `eza`/`bat` aliases, `zoxide`/`starship`/`fastfetch` hooks
- `starship/starship.toml` — Prompt symbols, git status, language indicators
- `fastfetch/config.jsonc` — Compact greeting card + battery health module
- `bat/config` — ANSI palette theme matching Kitty + italic text
- `btop/` — `btop.conf` + custom `pine-teal.theme`
- `gdrive/` — Credential-free `rclone` mount service, path auto-trigger, and Nautilus/Dolphin bookmark setup
- `x270/` — Optional ThinkPad X270 `bdprochot` MSR fix, `check-external-battery` monitor, and backlight udev rule
