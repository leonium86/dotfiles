# Dotfiles Engineering Diary (`report.md`)

> **Rule for future sessions:** Every change made to this repo gets a new dated entry at the **top** of this file with: what changed, why, root cause (if a bug), how it was verified, and any gotchas to remember. Think of this as the repo's memory so nothing gets forgotten or re-broken.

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
