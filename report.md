# Dotfiles Engineering Diary (`report.md`)

> **Rule for future sessions:** Every change made to this repo gets a new dated entry at the **top** of this file with: what changed, why, root cause (if a bug), how it was verified, and any gotchas to remember. Think of this as the repo's memory so nothing gets forgotten or re-broken.

---

## 2026-12-25 (f) — Persist Workflow & KDE Guardrails in `AGENTS.md`

**Base commit:** `852b2f3` (`main`)  
**Goal:** Persist the reusable behaviors learned from recent sessions via `/learn` so future sessions follow the completion workflow, theme invariants, and KDE Plasma 6 guardrails automatically.

### What Changed
- **[`AGENTS.md`](AGENTS.md):** Created repo-scoped rule file covering:
  - Always updating `report.md`, committing, and pushing `origin/main` after changes (with `leonium86 <leonium86@users.noreply.github.com>` fallback if git identity is unset).
  - Never committing generated runtime files.
  - Hololive palette invariants (dark-mode only, distinct hue separation, model/wallpaper fidelity, `#RRGGBB` & WCAG checks).
  - Key KDE Plasma 6.8.4 guardrails (`AccentColor` clearing, `hololive-active` overlay + cache flush, `frameContrast`, never editing `appletsrc` while `plasmashell` runs, compiled `Osd.qml`).
- **`~/.gemini/config/AGENTS.md` (machine-local, outside git):** Added a 3-line pointer so sessions launched from `/home/leo` read and follow `~/dotfiles/AGENTS.md` and `~/dotfiles/report.md`.

### Verification
- Checked file sizes (both well under the 24 KB per-file rule cap).
- Confirmed `AGENTS.md` and `report.md` are committed cleanly and pushed to `origin/main`.

---

## 2026-12-25 (e) — Redesign All 8 Hololive Palettes for Pronounced Hue Separation & Model Faithfulness

**Base commit:** `c00bd72` (`main`, uncommitted changes alongside `2026-12-25 (d)`)  
**Issue reported:** Existing themes looked too similar (four dark-navy blues: `suisei`/`gura`/`pekora`/`kronii`; two dark-plum pinks: `calli`/`miko`; teal-heavy `fauna`). Wanted each palette to be more pronounced and unmistakably distinct while staying faithful to each VTuber's official model (and matching the repo's wallpapers).

### What Changed
- Reworked all 8 files in [`themes/palettes/`](themes/palettes/) (`BG`, `BG_DARK`, `SURFACE`, `SEL`, `FG`, `FG_BRIGHT`, `MUTED`, `DIM`, `PRIMARY`, `SECONDARY`, `TERTIARY`, `OK`/`WARN`/`ERR`, ANSI `C0–C15`, `GRAD_*`) so each talent owns a unique slice of the 360° color wheel (minimum primary hue gap **22°**, `pekora` 25° → `kronii` 48°):
  - **`fauna`** (*Deep Forest Moss & Antler Gold*): shifted from cyan-teal to emerald `#52e081` + sunlit moss `#d4e67b` + antler gold `#e8b954` on moss `#0a140e` (140°).
  - **`suisei`** (*Starry Sapphire & Comet Gold*): royal comet blue `#3b9eff` + star gold `#ffd84d` + crimson ribbon `#ff4d6d` on midnight indigo `#080e21` (210°).
  - **`gura`** (*Abyssal Aqua & Sharkfin Coral*): electric aqua `#00e0f5` + coral red `#ff5c77` + foam `#8ff4ff` on deep ocean teal `#06141c` (185°).
  - **`calli`** (*Obsidian Black & Reaper Crimson*): separated from `miko` with cold obsidian `#0e090a` + blood crimson `#ff3b52` + dusty rose hair `#ff9eb5` + scythe gold `#f5c542` (353°).
  - **`ina`** (*Void Ink & Tako Halo Gold*): vivid amethyst `#b96eff` + tako halo amber-gold `#e6b84c` + lavender `#e0b8ff` on void ink purple `#110a1c` (271°).
  - **`miko`** (*Sakura Blossom & Shrine Gold*): warm blossom plum `#1a0d16` + bright sakura pink `#ff6ec7` + suzu bell gold `#ffd166` + vermilion `#ff4757` (323°).
  - **`pekora`** (*Carrot Orange & Bunny Periwinkle*): vivid carrot orange `#ff7a1a` + bunny periwinkle `#7ea6ff` + crimson `#ff4d6d` on midnight blue `#0b0e1e` (25°).
  - **`kronii`** (*Midnight Navy & Clockwork Gold*): Ouro clockwork gold `#f5d042` + sapphire hair `#5498ff` + pale gold `#ffea8f` on jet-midnight navy `#080c17` (48°).
- **[`themes/README.md`](themes/README.md):** Updated the Available Themes subtitle table to match.

### Verification
- Python validation confirmed all required keys and `#RRGGBB` format across all 8 palettes.
- WCAG contrast check passed across every theme (`PRIMARY`/`BG`: 5.65–13.00:1, `SECONDARY`/`BG`: 6.27–13.86:1, `PRIMARY`/`SURFACE`: 5.25–11.77:1, `FG`/`BG`: 15.81–16.65:1, `FG_BRIGHT`/`SEL`: 9.71–14.74:1).
- Cycled all 8 themes live (`--no-wallpaper`) and visually inspected the stacked panel capture (`all_8_panels.png`); left live on `pekora`.

---

## 2026-12-25 (d) — Theme Panel Letters & Symbolic Icons + Diagnose Plasma 6.8.4 Clipped OSD

**Base commit:** `c00bd72` (`main`)  
**Issues reported:**
1. Volume/brightness flyout OSD was clipped vertically in half (`20 px` tall).
2. Panel letters and symbolic icons (clock, thermal monitor, netspeed, tray, `AndromedaLauncher` button, show desktop) stayed plain off-white (`$FG`) instead of matching the active palette.

### Findings & Root Causes
1. **Clipped OSD (`20 px` tall):**
   - KWin probe confirmed `org.kde.plasmashell` (`osd=true`) had `geom={"x":544,"y":482,"w":278,"h":20}` and `min={"w":20,"h":20}` for both `volumeChanged` and single-line `showText` (deterministic across `miko` and `pekora`).
   - Upstream cause: Plasma `6.8.4-2`'s newly rewritten `Osd.qml` (`/usr/lib64/qt6/qml/org/kde/plasma/workspace/osd/Osd.qml`, compiled into `libplasmashell_osd.so`) binds `height: mainItem.implicitHeight + topPadding + bottomPadding` with no minimum height fallback, unlike `width` (`Math.max(..., Kirigami.Units.gridUnit * 15)`). On initial open after `plasmashell` restart (`21:08:25`), `OsdWindow` got stuck at its `20 px` minimum until a height change forced layout re-evaluation.
   - Triggering a 4-line `showText` (`h=100`) snapped it back; subsequent `volumeChanged`, `brightnessChanged`, single-line `showText`, hiding/reopening, `apply-theme.sh`, and a fresh `plasmashell` restart all stayed at the correct **`h=40 px`**. No hacky fake popup was added to `apply-theme.sh`.
2. **Unthemed panel text & symbolic icons:**
   - Using Plasma's `default` desktop theme made panels pull `[Colors:Window] ForegroundNormal` directly from `kdeglobals`, which is intentionally near-white (`$FG`) for Qt/GTK app legibility.
   - All 8 palettes pass strong WCAG contrast against `BG` (`PRIMARY`: 5.24–10.03:1, `SECONDARY`: 7.58–13.08:1; on `SURFACE`: `PRIMARY` 4.71–8.82:1).

### What Changed
- **[`themes/apply-theme.sh`](themes/apply-theme.sh):**
  - Added `DESKTOP_THEME_ID="hololive-active"` and `DESKTOP_THEME_DIR="$HOME/.local/share/plasma/desktoptheme/$DESKTOP_THEME_ID"`.
  - In `apply_kde_colorscheme()` (still gated by `--no-kde-colors`), generates a lightweight SVG-free Plasma desktop theme overlay (`metadata.json`, `plasmarc`, `colors`) that inherits Breeze SVGs from `default`.
  - Overrides **only** `[Colors:Window]` `ForegroundNormal=$primary` and `ForegroundInactive=$secondary` in the overlay's `colors` file — tinting panel text and all symbolic panel icons (`AndromedaLauncher`, `netspeedWidget`, `thermalmonitor`, system tray, ThinkPad fan icon, digital clock, show desktop, OSD) while keeping Qt/GTK apps and popup views/buttons/tooltips on readable `$FG`.
  - Clears `~/.cache/plasma_theme_hololive-active*.kcache` and applies `hololive-active` via `plasma-apply-desktoptheme` (bouncing via `default` when already active) for instant live updates with zero `plasmashell` restarts.
- **[`themes/README.md`](themes/README.md):** Documented `~/.local/share/plasma/desktoptheme/hololive-active/`.

### Verification
- `bash -n themes/apply-theme.sh` passed.
- Verified live switch `pekora` → `miko` → `pekora` (`--no-wallpaper`) with `plasmashell` PID unchanged (`32086` → `32086`) and zero new journal entries.
- Captured & visually inspected panel crops for both `pekora` (`#818cf8`) and `miko` (`#f472b6`) plus volume OSD (`#818cf8`, full `h=40 px` with speaker icon, bar, and `75%` unclipped).
- Confirmed `OSDPROBE` stayed `{"x":544,"y":472,"w":278,"h":40}` after theme switch.

### Gotcha to Remember
- **Plasma 6.8.4 `Osd.qml` compiled into `libplasmashell_osd.so`:** User-space look-and-feel overrides no longer intercept the OSD. If the OSD ever gets stuck at `h=20 px` again after a `plasmashell` start, either restart `plasma-plasmashell.service` or send a transient multi-line `org.kde.osdService.showText` call to force `OsdWindow` to re-evaluate `height`.
- **Desktop theme color cache:** Switching `hololive-active`'s `colors` file in-place requires deleting `~/.cache/plasma_theme_hololive-active*.kcache` and bouncing `default` → `hololive-active` via `plasma-apply-desktoptheme`.

---

## 2026-12-25 (c) — Full Dark-Mode KDE Theming (Windows, Panel, GTK, Breeze Outline & `AndromedaLauncher` Option B)

**Base commit:** `5a72de6` (`main`)  
**Goal:** Automate dark-mode KDE Plasma 6 theming across windows, panel, popups, GTK 3/4 apps, Breeze window outlines, and `AndromedaLauncher` multi-stop gradients directly from `themes/palettes/*.env`, with zero per-theme KDE files checked into git and automatic discovery of future palettes.

### What Changed
- **[`themes/apply-theme.sh`](themes/apply-theme.sh):**
  - Added `build_theme_list()` to auto-discover any extra `themes/palettes/*.env` files beyond `THEME_ORDER` (sorted alphabetically) and `validate_palette()` to verify required keys and `#RRGGBB` format before generating configs.
  - Added `--no-kde-colors` opt-out flag (KDE color/outline/launcher sync runs **by default** on KDE sessions).
  - Added `apply_kde_colorscheme()` (dark-mode only):
    - Generates `~/.local/share/color-schemes/Hololive-${THEME_ID}.colors` (pruning stale `Hololive-*.colors` for deleted palettes).
    - Uses `$SEL`/`$FG_BRIGHT` for `[Colors:Selection]` (softer dark-mode selection instead of neon `$PRIMARY` blocks), `$SURFACE`/`$BG_DARK`/`$PRIMARY` for `[Colors:Header]` & `[WM]`, and `frameContrast=0.38` in `[KDE]`.
    - Keeps Plasma desktop theme on `default` so panels/popups inherit `kdeglobals` automatically (GTK 3/4 follows via `colorreload-gtk-module`).
    - Clears any stale `kdeglobals [General] AccentColor` **before** calling `plasma-apply-colorscheme` (prevents Plasma 6 from re-tinting `[Colors:Selection]`/`DecorationFocus` with the previous theme's accent). Bounces via `BreezeDark` if re-applying the same scheme ID.
    - Ensures `breezerc [Common] OutlineEnabled=true`, `RoundedCorners=true`, `kdeglobals [KDE] frameContrast=0.38`, and calls `KWin.reconfigure`.
  - Added `apply_launcher_theme()` (**Option B**): pushes `useCustomGlow=true`, `glowColor1`/`glowColor2` (`$PRIMARY`/`$SECONDARY`), `avatarGradient1/2/3` (`$GRAD_A`/`$GRAD_B`/`$GRAD_C`), and `indicatorColor` (`$PRIMARY`) to live `AndromedaLauncher` widgets via `PlasmaShell.evaluateScript` + `reloadConfig()` (never edits `appletsrc` directly while `plasmashell` runs).
- **[`kde/plasmoids/AndromedaLauncher/`](kde/plasmoids/AndromedaLauncher/):**
  - Added `useCustomGlow`, `glowColor1`, `glowColor2`, `avatarGradient1`, `avatarGradient2`, `avatarGradient3` to [`contents/config/main.xml`](kde/plasmoids/AndromedaLauncher/contents/config/main.xml).
  - Updated [`contents/ui/MainView.qml`](kde/plasmoids/AndromedaLauncher/contents/ui/MainView.qml) and [`contents/ui/UserAvatar.qml`](kde/plasmoids/AndromedaLauncher/contents/ui/UserAvatar.qml) to use custom hex entries when `useCustomGlow` is `true`, keeping existing 0/1/2 presets as fallback.
  - Reinstalled live into `~/.local/share/plasma/plasmoids/AndromedaLauncher` and restarted `plasma-plasmashell.service` once to register the new KCfg schema keys.
- **[`kde/setup-kde.sh`](kde/setup-kde.sh):**
  - Guarded `do_save()` to skip snapshotting `kdeglobals` when the live `ColorScheme` starts with `Hololive-` (keeps Breeze Dark baseline clean).
  - Called `themes/apply-theme.sh "$active_theme" --no-wallpaper` at the end of `do_install()` so fresh installs immediately apply matching KDE colors, outlines, and launcher gradients.
- **[`themes/README.md`](themes/README.md):** Documented `--no-kde-colors`, `Hololive-<id>.colors`, Breeze outline tuning, `AndromedaLauncher` live gradient sync, and the 3-step "Add a New Palette" workflow.

### Verification
- `bash -n themes/apply-theme.sh kde/setup-kde.sh` and `main.xml` XML parse passed.
- `themes/apply-theme.sh --dry-run pekora` previewed `.colors`, `breezerc`, `frameContrast=0.38`, and `AndromedaLauncher` gradient payloads.
- Verified palette auto-discovery (`_zztest.env` appeared as #9 in `--list`) and validation (rejected `PRIMARY="nothex"`).
- Tested live switch `pekora` → `fauna` (`--no-wallpaper`) with zero `plasmashell` restarts:
  - `pekora`: `[Colors:Selection] BackgroundNormal=35,48,84`, `DecorationFocus=129,140,248`, `Window BackgroundNormal=12,16,29`.
  - `fauna`: `[Colors:Selection] BackgroundNormal=30,63,59`, `DecorationFocus=45,212,191`, `Window BackgroundNormal=11,20,20`.
  - `breezerc`: `OutlineEnabled=true`, `RoundedCorners=true`; `kdeglobals`: `frameContrast=0.38`.
  - Live `AndromedaLauncher` config updated (`useCustomGlow=true`, palette hexes, `indicatorColor`).
- Journal check: zero new errors from our edits (two pre-existing upstream `AndromedaLauncher` warnings remain: empty dialog / `MenuRepresentation.qml:175` height binding loop).

### Gotcha to Remember
- **Plasma 6 `AccentColor` override:** Never leave/write `kdeglobals [General] AccentColor` alongside a custom `.colors` scheme — Plasma 6 re-tints `[Colors:Selection]` and `DecorationFocus` with the stale `AccentColor` on every subsequent `plasma-apply-colorscheme` call. Clearing `AccentColor` *before* calling `plasma-apply-colorscheme` keeps exact palette RGBs.
- **Breeze outline intensity on Plasma 6.8.4:** `OutlineIntensity` is gone; Breeze reads `kdeglobals [KDE] frameContrast` (0.0–1.0) plus `breezerc [Common] OutlineEnabled=true`.

---

## 2026-12-25 (b) — Fix `fastfetch` & `fish` Live Theme Sync

**Base commit:** `1690471` (`main`)  
**Issue reported:** `fastfetch` and `fish` did not follow the active Hololive VTuber theme properly (tested while on `pekora`: `#818cf8` indigo / `#67e8f9` cyan).

### Root Causes
1. **`fastfetch`:** [`fastfetch/config.jsonc`](fastfetch/config.jsonc) hardcoded ANSI `"cyan"`/`"36"` and `"green"`/`"32"` for logo, title, and all keys, and [`themes/apply-theme.sh`](themes/apply-theme.sh) generated no themed `fastfetch` config. Themes whose primary accent isn't cyan/green (`pekora`, `calli`, `miko`, `ina`, `kronii`) showed mismatched colors.
2. **`fish`:**
   - `theme` in [`fish/config.fish`](fish/config.fish) was an `alias` to `themes/apply-theme.sh` (which runs in a subshell and only reloads Kitty/tmux), so running `theme <id>` inside Fish left Fish's syntax/pager colors, `FZF_DEFAULT_OPTS`, `STARSHIP_CONFIG`, and `LG_CONFIG_FILE` stuck on the previous theme until manually running `reload`.
   - Four Fish 4 theme variables (`fish_color_cwd_root`, `fish_color_host_remote`, `fish_color_status`, `fish_color_history_current`) were unset in `theme.fish` and fell back to `--theme=default`.

### Fixes
- **[`fastfetch/config.jsonc`](fastfetch/config.jsonc):** Changed title `format` from `"{user-name}@{host-name}"` (which printed plain uncolored text) to `"{user-name-colored}{at-symbol-colored}{host-name-colored}"` so `user`/`@`/`host` use the palette colors.
- **[`themes/apply-theme.sh`](themes/apply-theme.sh):**
  - Generates `~/.config/dotfiles-theme/fastfetch.jsonc` from `fastfetch/config.jsonc`, replacing hardcoded ANSI color keys with the active palette's truecolor hex values (`$PRIMARY`, `$SECONDARY`, `$MUTED`).
  - Adds the 4 missing Fish 4 color variables to `theme.fish` so zero variables remain on `--theme=default`.
  - Wraps `fastfetch` in `theme.fish` to pass `-c ~/.config/dotfiles-theme/fastfetch.jsonc` when present.
- **[`fish/config.fish`](fish/config.fish):**
  - Replaced `alias theme=...` with a `function theme` wrapper that automatically re-sources `~/.config/dotfiles-theme/theme.fish` after switching (skipping on `--list`, `--dry-run`, `-h`/`--help`, or non-zero exit).
  - Updated `fish_greeting` to pass `-c ~/.config/dotfiles-theme/fastfetch.jsonc` when present.
- **[`themes/README.md`](themes/README.md):** Documented `~/.config/dotfiles-theme/fastfetch.jsonc`.

### Verification
- `bash -n themes/apply-theme.sh`, `fish -n fish/config.fish`, and `fish -n ~/.config/dotfiles-theme/theme.fish` passed.
- Re-applied `pekora` with `--no-wallpaper`:
  - `fastfetch --pipe false` inside Fish emits truecolor `38;2;129;140;248` (`#818cf8`) and `38;2;103;232;249` (`#67e8f9`).
  - `fish_config theme dump | grep "theme=default"` returns empty (100% synced).

### Gotcha to Remember
- Inside Fish, any command that modifies `theme.fish` must be wrapped in a **function** (not an `alias` / subprocess) if the current shell is supposed to pick up new colors immediately.

---

## 2026-12-25 — Kitty Shortcut, Duplicate Kickoff, InputActions Meld, Installer & Plasmoid Audit

**Base commit:** `0169f0f` (`main`)  
**Machine:** Fedora 45 (`x86_64`), KDE Plasma 6 (Wayland), ThinkPad fan control active

### What Changed

#### 1. Fixed `Ctrl+Alt+T` not opening `kitty`
- **Root cause:** `/usr/share/applications/kitty.desktop` has no `X-KDE-Shortcuts=` line, so KDE Plasma 6's `kglobalacceld` never creates `/component/kitty_desktop`. `kde/setup-kde.sh` cleared Konsole's binding and then tried to set `kitty.desktop:_launch` via D-Bus — which failed silently (and still returned exit `0`, skipping the `kglobalshortcutsrc` merge fallback).
- **Fix:**
  - Added [`kde/applications/kitty.desktop`](kde/applications/kitty.desktop) with `X-KDE-Shortcuts=Ctrl+Alt+T` (mirroring the existing `kde/applications/btop.desktop` pattern).
  - Updated [`kde/setup-kde.sh`](kde/setup-kde.sh): moved `org.kde.konsole.desktop:_launch` into `clear_first`, added a short `sleep 0.5` after `kbuildsycoca6` so `kglobalacceld` registers new `.desktop` files, and exited non-zero from `apply_shortcuts_live()` when any target is missing so `apply_shortcuts_file_merge()` runs as fallback.
  - Updated [`kde/README.md`](kde/README.md) to list `kitty.desktop` under `applications/`.
- **Live fix:** Installed to `~/.local/share/applications/kitty.desktop` and ran `kbuildsycoca6`.
- **Verified:** `org.kde.KGlobalAccel.action 201326676` (`Ctrl+Alt+T`) → `['kitty.desktop', '_launch', 'kitty', 'kitty']`; Konsole `_launch` is unbound (`@ai []`).

#### 2. Removed duplicate right-corner app launcher (`org.kde.plasma.kickoff`)
- **Root cause:** [`kde/config/plasma-org.kde.plasma.desktop-appletsrc`](kde/config/plasma-org.kde.plasma.desktop-appletsrc) already contained only `AndromedaLauncher` (`30`) and no Kickoff (`3`). However, `kde/setup-kde.sh` overwrote `~/.config/plasma-org.kde.plasma.desktop-appletsrc` while `plasmashell` was still running. Immediately afterwards, `plasma-apply-wallpaperimage` caused `plasmashell` to flush its stale in-memory panel (including default Kickoff widget `3`) back over the file, leaving Kickoff at the far right (`AppletOrder=30;4;5;29;28;6;7;23;24;3`).
- **Fix in [`kde/setup-kde.sh`](kde/setup-kde.sh):**
  - Added `preserve_live_activity_id()` so `[Containments][1]` keeps the machine's live `activityId` UUID.
  - Stops `plasma-plasmashell.service` before replacing a changed `plasma-org.kde.plasma.desktop-appletsrc`, starts it afterwards, and waits for `/PlasmaShell` on D-Bus (`wait_for_plasmashell()`).
  - Added `remove_duplicate_kickoff()` to remove any `org.kde.plasma.kickoff` widget from panels that also contain `AndromedaLauncher`.
- **Live fix:** Removed widget `3` (`kickoff`) via `org.kde.PlasmaShell.evaluateScript`, leaving `AndromedaLauncher`, `org.thinkpad.plasma.fan`, and the live `activityId` untouched.
- **Verified:** Live panel is `4:pager, 5:icontasks, 6:marginsseparator, 7:systemtray, 23:digitalclock, 24:showdesktop, 28:thermalmonitor, 29:netspeedWidget, 30:AndromedaLauncher` (`AppletOrder=30;4;5;29;28;6;7;23;24`).

#### 3. Melded InputActions into `--with-kde`
- **[`install.sh`](install.sh):** `--with-kde` now sets both `DO_KDE=true` and `DO_INPUTACTIONS=true`. Added `--no-inputactions` to opt out; kept `--with-inputactions` as a backwards-compatible alias.
- **[`kde/setup-kde.sh`](kde/setup-kde.sh):** Defaulted `DO_INPUTACTIONS=true` (added `--no-inputactions`; kept `--with-inputactions` as alias). If `install_inputactions` fails, it now warns and continues applying the remaining KDE settings instead of aborting.
- **[`README.md`](README.md) & [`kde/README.md`](kde/README.md):** Updated usage flags and InputActions documentation.
- **Verified live:** `/usr/bin/inputactions` and `kwin_gestures.so` are loaded in KWin, `TapToClick=true`, and `inputactions config issues` reports zero issues.

#### 4. Fixes from reviewing the earlier install
- **Active theme wallpaper sync ([`kde/setup-kde.sh`](kde/setup-kde.sh)):**
  - Read `~/.config/dotfiles-theme/current` *before* rendering `kscreenlockerrc` and `plasma-org.kde.plasma.desktop-appletsrc` so templates substitute the active theme directly instead of resetting the desktop to `fauna-desktop.webp`. Warn if `plasma-apply-wallpaperimage` fails.
  - Restored live desktop wallpaper to match the active theme (later switched by user from `calli` to `suisei`).
- **Optional package installs ([`install.sh`](install.sh)):**
  - `sudo dnf install -y lazygit yazi 2>/dev/null || true` previously aborted the entire transaction because `yazi` is missing from Fedora 45 default repos, silently skipping `lazygit` (`lazygit-0.68.0-1.fc45` *is* in `updates`).
  - Changed optional packages in `dnf`, `apt`, and `zypper` to install one package per command.
  - Added an official GitHub release fallback in `install.sh` to install `yazi` and `ya` into `~/.local/bin/` on `x86_64` and `aarch64` (matching `starship`/`zoxide`).
  - Installed **`yazi` `v26.9.1`** and **`ya` `v26.9.1`** live into `~/.local/bin/`.
- **Plasmoid fixes (repo & live):**
  - [`kde/plasmoids/org.kde.netspeedWidget/metadata.json`](kde/plasmoids/org.kde.netspeedWidget/metadata.json): Moved `"KPackageStructure": "Plasma/Applet"` out of `KPlugin` (where it was an array) to a top-level string, eliminating repeated Plasma 6 metadata mismatch warnings.
  - [`kde/plasmoids/org.kde.netspeedWidget/contents/ui/CompactRepresentation.qml`](kde/plasmoids/org.kde.netspeedWidget/contents/ui/CompactRepresentation.qml): Set `active: launchApplicationEnabled` on the `Launcher.qml` `Loader` so missing Plasma 5 module `org.kde.plasma.private.quicklaunch` is not loaded on startup.
  - [`kde/plasmoids/AndromedaLauncher/contents/ui/MainView.qml`](kde/plasmoids/AndromedaLauncher/contents/ui/MainView.qml): Changed `icon.width: icon.height` to `icon.width: 15`, eliminating the QML binding loop warning.
- **Reverted `fish/config.fish`:** Discarded the redundant `set -gx PATH "/home/leo/.local/bin" $PATH` appended by the Antigravity CLI installer (`fish_add_path -g ~/.local/bin ~/bin` is already on line 11).

#### 5. Live cleanup
- Removed 13 superseded `.bak.20261225*` backup files under `~/.config/` (including LibreOffice).
- Verified LibreOffice's `uno_packages` cache only holds the active `lu43226oqk.tmp` / `lu43226oqk.tmp_` directory (`unopkg list` clean).
- Restarted `plasma-plasmashell.service` and verified zero plasmoid warnings in `journalctl --user -u plasma-plasmashell.service`.

### Full Repo Audit (Pre-Commit Check)
- **Bash syntax (`bash -n`):** Passed for all 14 shell scripts (`install.sh`, `gdrive/setup-gdrive.sh`, `kde/setup-kde.sh`, `kde/inputactions/win11-vertical-swipe`, `libreoffice/setup-libreoffice.sh`, `themes/apply-theme.sh`, `thinkpad/fancontrol/**`, `thinkpad/x270/**`). All have `+x` permission.
- **Python syntax (`py_compile`):** Passed for all `.py` files.
- **Unit tests:** `thinkpad/fancontrol/tests` — **9/9 OK** (`0.021s`).
- **JSON / YAML / XML validation:** Passed for all config & metadata files (`kpackagetool6` clean for `org.kde.netspeedWidget`).
- **Secrets scan:** Clean (only mention of `client_secret` is prose in `gdrive/README.md`).
- **`.gitignore`:** Properly ignores `*.bak.*`, `__pycache__/`, `*.pyc`, `thinkpad/fancontrol/plasma/qml_plugin/build/`, `thinkpad/fancontrol/dist/`.

### Gotchas to Remember
- **Never edit `~/.config/plasma-org.kde.plasma.desktop-appletsrc` while `plasmashell` is running** — anything that triggers a save (`plasma-apply-wallpaperimage`, logout, widget tweak) will overwrite the file from in-memory state.
- **Third-party `.desktop` shortcuts on Plasma 6** require `X-KDE-Shortcuts=...` (under `kde/applications/`) or `kglobalacceld` won't expose a `/component/...` D-Bus object.
- **Non-default `kglobalshortcutsrc` entries only:** Once a `.desktop` file sets `X-KDE-Shortcuts=...`, `kglobalacceld` treats it as the default and won't echo it back into `~/.config/kglobalshortcutsrc` — verify live with `gdbus ... org.kde.KGlobalAccel.action <keycode>`.
- **`~/.config/fish/config.fish` is a symlink** into this repo, so external installers that append PATH lines to it will dirty `git status`.
- **Optional packages on `dnf`/`apt`/`zypper`:** Never bundle optional packages in a single install command — one missing package cancels the whole transaction.

### Pending Manual Actions (User)
- ~~**`lazygit`:**~~ Installed and verified (`0.68.0`, `/usr/bin/lazygit`, `rpm -V lazygit` clean).
- **Google Drive (`rclone`):** Deferred by user; connect anytime with `rclone config create gdrive drive scope=drive`.
- **Git identity:** `~/.gitconfig.local` not set on this machine yet — add `[user]` `name`/`email` locally when ready.

---

## Compiled Module Notes (from Folder READMEs)

> No standalone `report*` or `notes*` files exist in any subfolder or git history (only module `README.md` files). All key operational notes, defaults, and gotchas from those READMEs are compiled below.

### `themes/` — Hololive VTuber Theme Switcher ([`themes/README.md`](themes/README.md))
- 8 themes (`fauna` default, `suisei`, `gura`, `calli`, `ina`, `miko`, `pekora`, `kronii`).
- Generated theme files live under `~/.config/dotfiles-theme/`, `~/.config/btop/themes/hololive-active.theme`, and `~/.config/yazi/theme.toml` so switching themes (`theme <id>`) never dirties `git status`.
- On KDE Plasma 6, also updates desktop wallpaper (`plasma-apply-wallpaperimage`), lock screen (`kscreenlockerrc` `Image` & `PreviewImage`), and Plasma Login screen (`/etc/plasmalogin.conf` + `/var/lib/plasmalogin/wallpapers/`, using `sudo` when available). Skip with `--no-wallpaper`.
- Adding a new palette: copy a file in `themes/palettes/`, edit hex values/metadata, and add its ID to `THEME_ORDER` in `themes/apply-theme.sh`.

### `kde/` — KDE Plasma 6 & InputActions ([`kde/README.md`](kde/README.md))
- **`kwinrc` and `kglobalshortcutsrc` are safe-merged** so monitor `[Tiling]` UUIDs and `switch-to-activity-<uuid>` entries stay intact.
- **Touchpad prefs** (`NaturalScroll`, `TapToClick`, `PointerAcceleration=1.000`) are applied **in-place** inside existing TouchPad sections so device hardware IDs remain portable.
- **`./kde/setup-kde.sh --save`** skips `org.thinkpad.plasma.*` widgets (managed solely by `thinkpad/fancontrol/`) and only snapshots `.desktop` files already tracked in `kde/applications/`.
- **InputActions (`kwin_gestures`):** Built from official [InputActions installer](https://github.com/InputActions/installer) (`--ctl --kwin --overlay --latest-stable`) to avoid lagging Copr builds on Plasma 6.8+. Temporary installer files are removed afterwards.
  - Emergency suspend: hold `Backspace + Space + Enter` for 2 seconds.
  - Validate anytime with `inputactions config issues`.
- **Win11 shortcuts:** `Meta+Up`/`Down`/`Shift+Down` (`win11-window-shortcuts` KWin script), `Meta+Tab` Overview, `Meta+M` MinimizeAll, `Meta+Z` Tiles Editor, `Meta+Ctrl+D`/`F4` virtual desktops, `Meta+R` KRunner, `Meta+Shift+S` Spectacle snip (`Meta+Shift+R` region recording), `Ctrl+Alt+T` Kitty, `Ctrl+Shift+Esc` `btop++`.
- **Appearance & behavior:** Breeze Dark, `AnimationDurationFactor=0`, `FocusFollowsMouse` (800 ms), `FocusStealingPreventionLevel=2`, Dim Inactive (50), auto-hide floating bottom panel (thickness 34), Dolphin menubar hidden.

### `gdrive/` — Credential-Free Google Drive Mount ([`gdrive/README.md`](gdrive/README.md))
- Mounts `gdrive:` → `~/GoogleDrive` via `--vfs-cache-mode full` (5G max cache, 24h max age, 15s poll).
- `rclone-gdrive.service` uses `ConditionPathExists=%h/.config/rclone/rclone.conf` so it never crash-loops before OAuth login; `rclone-gdrive.path` watches `rclone.conf` and auto-starts on login.
- **Native Google Docs/Sheets** appear with size `0` (`-1` in `rclone lsf`) — edit those in the browser or save a `.docx`/`.xlsx` copy for LibreOffice.
- **Rate limits:** Shared rclone `client_id` can hit `403 RATE_LIMIT_EXCEEDED`; optionally apply your own Google Cloud Desktop OAuth `client_id`/`client_secret` locally (never commit credentials).

### `libreoffice/` — Microsoft 365 Dark & Office Defaults ([`libreoffice/README.md`](libreoffice/README.md))
- **Close LibreOffice before running `setup-libreoffice.sh`** (it overwrites `registrymodifications.xcu` on exit; the script checks for `soffice.bin`).
- **UI:** `Microsoft365Dark.oxt` (`LibreOfficeTheme=1`, `ApplicationAppearance=2`, `UseOnlyWhiteDocBackground=true`), Tabbed Ribbon (`notebookbar.ui`) across Writer/Calc/Impress/Draw, auto-picked Colibre Dark SVG icons.
- **Defaults:** `.docx`/`.xlsx`/`.pptx` (`WarnAlienFormat=false`), Writer `Calibri` (11 pt body/list, 14 pt headings via `Carlito`/`Caladea`/`Liberation`), Calc `Excel A1` (`Grammar=2`), 5-min local AutoRecovery (`UserAutoSaveEnabled=false`), local `.bak` backups.
- **Google Drive fixes:** `UseDocumentOOoLockFile=false` (keeps `UseDocumentSystemFileLocking=true`) and `TempFileNextToLocalFile=false` so no `.~lock.*#` or `.tmp` files pollute Drive. **Avoid editing the same Drive file on two devices at once.**
- **Revert extension:** `unopkg remove local.libreoffice.Microsoft365Dark`.

### `thinkpad/` & `thinkpad/fancontrol/` — Shared T480 Baseline ([`thinkpad/README.md`](thinkpad/README.md), [`thinkpad/fancontrol/README.md`](thinkpad/fancontrol/README.md))
- **Design:** Preserves normal ThinkPad behavior — default mode is firmware EC **`auto`** (zero writes to `/proc/acpi/ibm/fan` until changed). **No** `PowerProfiles`/`tuned-ppd` coupling, and **no** sleep-mode, CPU governor, RAPL, undervolt, or battery-threshold changes. Stock KDE Power & Battery widget stays untouched.
- **Sensors & safety (`/etc/thinkpad-fancontrol/config.json`):** Dynamic `coretemp`/`pch_*`/`acpitz`/`fan1_input` discovery (`iwlwifi*` display-only, excluded from CPU fan control); `restore_manual_on_boot: false`; `emergency_temp_c: 85.0` (recovers at `<= 77.0°C`); `max_sensor_failures: 3`; `PrepareForSleep` + `ExecStopPost` + `SIGTERM`/`SIGINT` restore EC `auto`.
- **PolicyKit:** `allow_active=yes` for modes and levels `0–7`; `auth_admin_keep` for `disengaged`.
- **Post-install reload (without reboot):** `sudo modprobe -r thinkpad_acpi && sudo modprobe thinkpad_acpi && sudo systemctl restart thinkpad-fancontrol.service`.
- **T480 hardware check:** Verify Thunderbolt 3 NVM firmware `>= 20` (`/sys/bus/thunderbolt/devices/0-0/nvm_version`) and manual authorization (`/sys/bus/thunderbolt/devices/domain0/security`).
- **Uninstall:** `./thinkpad/fancontrol/scripts/uninstall.sh --user` (or `sudo ... --all` / `--all --purge`); also cleans up legacy `org.thinkpad.plasma.t480fan` and `/usr/local/share/doc/thinkpad-t480-fancontrol`.

### `thinkpad/x270/` — X270-Only Extras ([`thinkpad/x270/README.md`](thinkpad/x270/README.md))
- **`battery-monitor/`:** User systemd service watching external `BAT1` and alerting when discharging at `<= 30%`.
- **`bdprochot/`:** Disables `BD PROCHOT` immediately, on boot, and after suspend/resume to prevent false CPU throttling (requires `sudo`; CLI: `sudo /usr/local/bin/bdprochot status`).
- **`udev/99-backlight.rules`:** Sets `ENV{ID_BACKLIGHT_CLAMP}="100%"` for Intel backlight devices.

---

## Earlier Repository History (from `git log`)

| Date | Commit | Summary |
| :--- | :--- | :--- |
| 2026-12-25 | `2e38557` | Fix Kitty shortcut, Kickoff duplication, meld InputActions, add yazi fallback & `report.md` |
| 2026-12-25 | `0169f0f` | Add `--with-inputactions` installer flag and enable `TapToClick` |
| 2026-12-25 | `a0b6de9` | Add Windows 11-style InputActions touchpad gestures to KDE setup |
| 2026-12-24 | `8c8a5d9` | Sync Plasma Login screen wallpaper with lock screen on theme switch |
| 2026-12-24 | `6b57909` | Add compressed Hololive theme wallpapers & wire KDE switching |
| 2026-12-24 | `26fac95` | Add Hololive VTuber theme switcher, `tmux`/`yazi`/`gh` & cleanup |
| 2026-12-24 | `ef3aae1` | Safe-merge KDE setup, sync live tweaks & finish Win11 shortcuts (`btop`) |
| 2026-12-24 | `7b940ec` | Add Windows 11-style KDE window shortcuts & KWin script |
| 2026-12-23 | `224d6c2` | Polish documentation, add module READMEs & fix script `--help` flags |
| 2026-12-23 | `e86d384` | Add LibreOffice Microsoft 365 Dark theme, defaults & Google Drive fixes |
| 2026-12-23 | `383c3a4` | Standardize tree around T480 baseline, remove X220 (`x220/fancontrol/README.md`), share fancontrol with X270 |
| 2026-12-23 | `810c72f` | Add ThinkPad T480 fan control (`--with-t480`) and sync T480 tweaks |
| 2026-12-08 | `0e46428` | Add ThinkPad X220 fan control (`--with-x220`, later removed in `383c3a4`) |
| 2026-12-04 | `de13a62` | Add KDE Plasma 6 setup, portable git/nano configs, and `--with-kde` flag |
| 2026-11-28 | `fa90985` | Update `README.md` |
| 2026-11-28 | `69366dc` | Reorganize `README.md` with full repo layout, flags, `gdrive`, and `x270` docs |
| 2026-11-28 | `5b5cc44` | Add credential-free rclone Google Drive setup for Nautilus and Dolphin |
| 2026-11-28 | `ce91e54` | Rename thinkpad extras to model-specific `x270` |
| 2026-11-28 | `395bcbf` | Add `bat`, `btop` (pine-teal theme), and optional ThinkPad extras |
| 2026-11-28 | `eeeee38` | Initial dotfiles setup (Deep Pine & Luminous Teal) |
