# Hololive VTuber Themes (`themes/`)

Interactive terminal/dev color theme system covering **Kitty**, **Fish**, **Starship**, **btop**, **tmux**, **git-delta**, **Yazi**, **Lazygit**, and **KDE Plasma 6 desktop, lock & login screen wallpapers**.

During `./install.sh`, you're prompted to pick a theme with live truecolor swatches right in the terminal. You can switch anytime afterward without dirtying `git status` — generated theme files live under `~/.config/dotfiles-theme/`.

## Usage

```bash
./themes/apply-theme.sh                  # Interactive picker with live color swatches
./themes/apply-theme.sh suisei           # Apply a theme directly (+ KDE wallpapers)
./themes/apply-theme.sh --no-wallpaper gura
./themes/apply-theme.sh --list           # List available themes
./themes/apply-theme.sh --dry-run gura
```

Inside Fish, you can also run `theme` (or `theme calli`) as a shortcut.

## Available Themes

| ID | VTuber | Palette |
| :--- | :--- | :--- |
| `fauna` | **Ceres Fauna** *(default)* | Deep Pine & Luminous Teal |
| `suisei` | **Hoshimachi Suisei** | Midnight Sapphire & Comet Cyan |
| `gura` | **Gawr Gura** | Abyssal Ocean & Sharkfin Cyan |
| `calli` | **Mori Calliope** | Obsidian & Reaper Rose |
| `ina` | **Ninomae Ina'nis** | Void Ink & Eldritch Violet |
| `miko` | **Sakura Miko** | Twilight Plum & Sakura Pink |
| `pekora` | **Usada Pekora** | Indigo Night & Carrot Periwinkle |
| `kronii` | **Ouro Kronii** | Clockwork Navy & Time Gold |

## Generated Targets

- `~/.config/dotfiles-theme/kitty.conf` *(included via `globinclude` in `kitty/kitty.conf`)*
- `~/.config/dotfiles-theme/theme.fish` *(sourced by `fish/config.fish`; sets `FZF_DEFAULT_OPTS`, Fish syntax, `STARSHIP_CONFIG`, `LG_CONFIG_FILE`)*
- `~/.config/dotfiles-theme/starship.toml`
- `~/.config/dotfiles-theme/tmux.conf` *(sourced by `tmux/tmux.conf`)*
- `~/.config/dotfiles-theme/gitconfig` *(included by `git/gitconfig`; activates `delta` pager when installed)*
- `~/.config/dotfiles-theme/lazygit.yml`
- `~/.config/dotfiles-theme/fastfetch.jsonc` *(generated from `fastfetch/config.jsonc` with truecolor hex; wrapped by `theme.fish` & `fish_greeting`)*
- `~/.config/btop/themes/hololive-active.theme`
- `~/.config/yazi/theme.toml`
- **KDE Plasma 6 (when `XDG_CURRENT_DESKTOP=KDE`):** sets desktop wallpaper via `plasma-apply-wallpaperimage`, lock screen (`Image` & `PreviewImage`) in `~/.config/kscreenlockerrc`, and Plasma Login screen (`/etc/plasmalogin.conf`, copying the lock wallpaper to `/var/lib/plasmalogin/wallpapers/` — prompts for `sudo` when available) using `themes/<id>-desktop.webp` and `<id>-lock.webp` (installed to `~/.local/share/wallpapers/dotfiles/themes/`, falling back to `kde/wallpapers/themes/`). Skip with `--no-wallpaper`.

## Adding a New Palette

Copy any file in `themes/palettes/`, edit its hex colors and metadata, and add its ID to `THEME_ORDER` in [`apply-theme.sh`](apply-theme.sh).
