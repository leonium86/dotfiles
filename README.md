# Dotfiles — Deep Pine & Luminous Teal

Portable setup for **Kitty + Fish + Starship + Fastfetch + JetBrainsMono Nerd Font** across Linux distros (Fedora, Arch, Ubuntu/Debian, openSUSE).

## One-Line Install (on any fresh Linux distro)

Replace `<YOUR_GITHUB_USER>` and `<REPO>` with your GitHub details after pushing:

```bash
git clone https://github.com/<YOUR_GITHUB_USER>/<REPO>.git ~/dotfiles && ~/dotfiles/install.sh
```

Or via `curl`:

```bash
REPO_URL="https://github.com/<YOUR_GITHUB_USER>/<REPO>.git" bash -c "$(curl -fsSL https://raw.githubusercontent.com/<YOUR_GITHUB_USER>/<REPO>/main/install.sh)"
```

### Installer Flags
- `./install.sh --links-only` — Only symlink the configs (skip packages, font, and `chsh`)
- `./install.sh --no-packages` — Skip package manager installs
- `./install.sh --no-font` — Skip Nerd Font download
- `./install.sh --no-shell` — Skip changing default login shell to `fish`
- `./install.sh --dry-run` — Preview what would run without modifying anything

## Included Configs (with inline toggle comments)
- `kitty/kitty.conf` — Terminal theme, transparency/blur, cursor trail, powerline tab bar
- `fish/config.fish` — Colors, `fzf` theme, `eza`/`bat` aliases, `zoxide`/`starship`/`fastfetch` hooks
- `starship/starship.toml` — Prompt symbols, git status, language indicators
- `fastfetch/config.jsonc` — Compact greeting card + battery health module
