# Dotfiles Repository Guidelines

## Completion Workflow (Always)
- After finishing any change to this repo, **always**:
  1. Add a new dated entry at the **top** of `report.md` covering what changed, why, root cause (if a bug), how it was verified, and any gotchas.
  2. Stage only the task's files, commit with a concise descriptive message, and `git push origin main`.
- If `git config user.name` / `user.email` is unset (e.g., `~/.gitconfig.local` not configured yet), commit with:
  `-c user.name="leonium86" -c user.email="leonium86@users.noreply.github.com"`.
- Never commit generated runtime files (`~/.config/dotfiles-theme/`, `~/.local/share/color-schemes/Hololive-*.colors`, `~/.local/share/plasma/desktoptheme/hololive-active/`).

## Hololive Theme Design Invariants
- **Dark-mode only:** Do not add light-mode branches or check per-theme KDE files into git. Everything is generated dynamically from `themes/palettes/*.env`.
- **Distinct & faithful:** Each VTuber palette must be pronounced and clearly separated on the color wheel while staying faithful to the official character model and matching `kde/wallpapers/themes/<id>-desktop.webp`. Verify `#RRGGBB` format, hue separation, and WCAG contrast against `BG`/`SURFACE` when editing palettes.

## KDE Plasma 6 Guardrails
- Clear `kdeglobals [General] AccentColor` *before* calling `plasma-apply-colorscheme` (otherwise Plasma 6 re-tints `[Colors:Selection]`/`DecorationFocus` with the previous theme's accent).
- Panel letters and symbolic icons are tinted via the SVG-free `~/.local/share/plasma/desktoptheme/hololive-active/` overlay (`[Colors:Window]` `ForegroundNormal`/`ForegroundInactive` only, keeping apps/popups on `$FG`). When updating it in place, remove `~/.cache/plasma_theme_hololive-active*.kcache` and bounce `default` → `hololive-active` via `plasma-apply-desktoptheme`.
- On Plasma 6.8.4, Breeze outline strength is `kdeglobals [KDE] frameContrast` (not `OutlineIntensity`).
- Never edit `~/.config/plasma-org.kde.plasma.desktop-appletsrc` while `plasmashell` is running; use `org.kde.PlasmaShell.evaluateScript` + `reloadConfig()` for live widget updates.
- Plasma 6.8.4 compiles `Osd.qml` into `libplasmashell_osd.so`; user-space look-and-feel overrides do not intercept it, and scripts must not emit fake popups as a workaround.
