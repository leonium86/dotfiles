# Hololive VTuber Themes (`themes/`)

Interactive **dark-mode** color theme system covering **Kitty**, **Fish**, **Starship**, **btop**, **tmux**, **git-delta**, **Yazi**, **Lazygit**, **fastfetch**, **KDE Plasma 6 windows/panel/GTK color schemes & Breeze outlines**, **`AndromedaLauncher` gradients**, and **desktop, lock & login screen wallpapers**.

During `./install.sh`, you're prompted to pick a theme with live truecolor swatches right in the terminal. You can switch anytime afterward without dirtying `git status` — generated theme files live under `~/.config/dotfiles-theme/`.

## Usage

```bash
./themes/apply-theme.sh                  # Interactive picker with live color swatches
./themes/apply-theme.sh suisei           # Apply a theme directly (+ KDE wallpapers)
./themes/apply-theme.sh --no-wallpaper gura
./themes/apply-theme.sh --no-kde-colors gura
./themes/apply-theme.sh --list           # List available themes
./themes/apply-theme.sh --dry-run gura
```

Inside Fish, you can also run `theme` (or `theme calli`) as a shortcut.

## Available Themes

| ID | VTuber | Palette |
| :--- | :--- | :--- |
| `fauna` | **Ceres Fauna** *(default)* | Deep Forest Moss & Antler Gold |
| `suisei` | **Hoshimachi Suisei** | Starry Sapphire & Comet Gold |
| `gura` | **Gawr Gura** | Abyssal Aqua & Sharkfin Coral |
| `calli` | **Mori Calliope** | Obsidian Black & Reaper Crimson |
| `ina` | **Ninomae Ina'nis** | Void Ink & Tako Halo Gold |
| `miko` | **Sakura Miko** | Sakura Blossom & Shrine Gold |
| `pekora` | **Usada Pekora** | Carrot Orange & Bunny Periwinkle |
| `kronii` | **Ouro Kronii** | Midnight Navy & Clockwork Gold |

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
- `~/.local/share/color-schemes/Hololive-<id>.colors` *(generated dark-mode KDE color scheme; `[Colors:Selection]` uses `$SEL`/`$FG_BRIGHT`, `[Colors:Header]` & `[WM]` map `$SURFACE`/`$BG_DARK`/`$PRIMARY`, `[KDE]` sets `frameContrast=0.38`)*
- `~/.local/share/plasma/desktoptheme/hololive-active/` *(lightweight SVG-free Plasma desktop theme overlay inheriting Breeze SVGs; overrides `[Colors:Window]` `ForegroundNormal`→`$PRIMARY` & `ForegroundInactive`→`$SECONDARY` so panel letters & symbolic icons match the active theme while Qt/GTK apps and popup views keep readable `$FG`)*
- **KDE Plasma 6 (when `XDG_CURRENT_DESKTOP=KDE`):**
  - Applies `hololive-active` via `plasma-apply-desktoptheme` (flushing `~/.cache/plasma_theme_hololive-active*.kcache` and bouncing via `default` when re-applying so panel letters, clock, tray & symbolic icons re-tint live without restarting `plasmashell`).
  - Applies `Hololive-<id>` via `plasma-apply-colorscheme` (clearing any stale `AccentColor` override first so Plasma never re-tints `[Colors:Selection]` or `DecorationFocus` with the previous theme), sets `frameContrast=0.38` in `kdeglobals`, ensures `OutlineEnabled=true` & `RoundedCorners=true` in `~/.config/breezerc`, and calls `KWin.reconfigure`.
  - Pushes `useCustomGlow=true`, `glowColor1`/`glowColor2` (`$PRIMARY`/`$SECONDARY`), `avatarGradient1/2/3` (`$GRAD_A`/`$GRAD_B`/`$GRAD_C`), and `indicatorColor` (`$PRIMARY`) to live `AndromedaLauncher` widgets via `PlasmaShell.evaluateScript` (never edits `appletsrc` directly while `plasmashell` runs).
  - Skip colors/outlines/launcher sync with `--no-kde-colors`.
  - Updates desktop wallpaper via `plasma-apply-wallpaperimage`, lock screen (`Image` & `PreviewImage`) in `~/.config/kscreenlockerrc`, and Plasma Login screen (`/etc/plasmalogin.conf`, copying the lock wallpaper to `/var/lib/plasmalogin/wallpapers/` — prompts for `sudo` when available) using `themes/<id>-desktop.webp` and `<id>-lock.webp` (installed to `~/.local/share/wallpapers/dotfiles/themes/`, falling back to `kde/wallpapers/themes/`). Skip with `--no-wallpaper`.

## Adding a New Palette

1. Copy any file in `themes/palettes/` to `themes/palettes/<id>.env` and fill in the dark-mode `#RRGGBB` hex values and metadata (`validate_palette()` verifies all required keys before writing anything).
2. *(Optional)* Add `kde/wallpapers/themes/<id>-desktop.webp` and `<id>-lock.webp`.
3. Run `theme <id>` — `--list` and the interactive picker auto-discover new `*.env` files without editing `apply-theme.sh` or any KDE/QML file. *(Optionally add `<id>` to `THEME_ORDER` to control its menu position.)*
