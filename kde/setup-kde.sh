#!/usr/bin/env bash
# =============================================================================
# Portable KDE Plasma 6 Preferences & Assets Setup
# =============================================================================
# Usage:
#   ./kde/setup-kde.sh                     # Apply saved KDE configs, scripts, plasmoids, wallpapers & InputActions
#   ./kde/setup-kde.sh --no-inputactions   # Skip building & installing the InputActions KWin plugin
#   ./kde/setup-kde.sh --with-inputactions # Backwards-compatible alias (InputActions is enabled by default)
#   ./kde/setup-kde.sh --no-packages       # Skip package installs (used with InputActions build)
#   ./kde/setup-kde.sh --save              # Snapshot current live KDE settings back into repo
#   ./kde/setup-kde.sh --dry-run           # Preview install actions without making changes
# =============================================================================

set -euo pipefail

KDE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_SRC="$KDE_DIR/config"
PLASMOID_SRC="$KDE_DIR/plasmoids"
KWINSCRIPT_SRC="$KDE_DIR/kwin-scripts"
INPUTACTIONS_SRC="$KDE_DIR/inputactions"
APPS_SRC="$KDE_DIR/applications"
WALLPAPER_SRC="$KDE_DIR/wallpapers"

WALLPAPER_DEST="$HOME/.local/share/wallpapers/dotfiles"
PLASMOID_DEST="$HOME/.local/share/plasma/plasmoids"
KWINSCRIPT_DEST="$HOME/.local/share/kwin/scripts"
INPUTACTIONS_CFG_DEST="$HOME/.config/inputactions/config.yaml"
INPUTACTIONS_SCRIPT_DEST="$HOME/.local/bin/win11-vertical-swipe"
APPS_DEST="$HOME/.local/share/applications"

MODE="install"
DRY_RUN=false
DO_INPUTACTIONS=true
DO_PACKAGES=true

for arg in "$@"; do
    case "$arg" in
        --dry-run)           DRY_RUN=true ;;
        --with-inputactions) DO_INPUTACTIONS=true ;;
        --no-inputactions)   DO_INPUTACTIONS=false ;;
        --no-packages)       DO_PACKAGES=false ;;
        --save)              MODE="save" ;;
        -h|--help)
            sed -n '2,11p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

log()  { printf "\033[1;36m==>\033[0m %s\n" "$*"; }
warn() { printf "\033[1;33m[warn]\033[0m %s\n" "$*" >&2; }

run() {
    if $DRY_RUN; then
        printf "  [dry-run] %s\n" "$*"
    else
        "$@"
    fi
}

# Config files managed directly (repo_name:home_relative_dst)
# Note: kwinrc and kglobalshortcutsrc are merged safely instead of overwritten
# so machine-specific monitor/activity UUIDs stay intact.
CONFIG_MAP=(
    "kdeglobals:.config/kdeglobals"
    "dolphinrc:.config/dolphinrc"
    "plasmashellrc:.config/plasmashellrc"
    "powermanagementprofilesrc:.config/powermanagementprofilesrc"
    "gtk-3.0-settings.ini:.config/gtk-3.0/settings.ini"
    "gtk-4.0-settings.ini:.config/gtk-4.0/settings.ini"
    "xsettingsd.conf:.config/xsettingsd/xsettingsd.conf"
)

# Config files containing __WALLPAPER_DIR__ placeholders
TEMPLATED_MAP=(
    "kscreenlockerrc:.config/kscreenlockerrc"
    "plasma-org.kde.plasma.desktop-appletsrc:.config/plasma-org.kde.plasma.desktop-appletsrc"
)

install_file_if_changed() {
    local src="$1"
    local dst="$2"

    run mkdir -p "$(dirname "$dst")"

    if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
        log "Up to date: $dst"
        return
    fi

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        local backup="${dst}.bak.$(date +%Y%m%d%H%M%S)"
        log "Backing up existing $dst -> $backup"
        run mv "$dst" "$backup"
    fi

    log "Installing $dst"
    run cp "$src" "$dst"
}

apply_touchpad_settings() {
    local dst="$HOME/.config/kcminputrc"
    local src="$CONFIG_SRC/kcminputrc"

    if [ ! -f "$dst" ]; then
        install_file_if_changed "$src" "$dst"
        return
    fi

    if cmp -s "$src" "$dst"; then
        log "Up to date: $dst"
        return
    fi

    # Update any existing TouchPad section in-place so hardware IDs stay portable
    if command -v python3 >/dev/null 2>&1 && grep -qiE "TouchPad|Synaptics" "$dst"; then
        log "Applying touchpad settings to existing device section in $dst..."
        if $DRY_RUN; then
            echo "  [dry-run] update TouchPad settings in $dst"
            return
        fi
        python3 - "$dst" <<'PY'
import sys

path = sys.argv[1]
prefs = {
    "NaturalScroll": "true",
    "PointerAcceleration": "1.000",
    "PointerAccelerationProfile": "1",
    "TapToClick": "true",
}

with open(path, "r", encoding="utf-8") as f:
    lines = f.read().splitlines()

out = []
in_touchpad = False
seen_keys = set()

def flush_missing():
    for k, v in prefs.items():
        if k not in seen_keys:
            out.append(f"{k}={v}")

for line in lines:
    stripped = line.strip()
    if stripped.startswith("[") and stripped.endswith("]"):
        if in_touchpad:
            flush_missing()
        low = stripped.lower()
        in_touchpad = ("touchpad" in low) or ("synaptics" in low)
        seen_keys = set()
        out.append(line)
        continue

    if in_touchpad and "=" in line:
        key = line.split("=", 1)[0].strip()
        if key in prefs:
            out.append(f"{key}={prefs[key]}")
            seen_keys.add(key)
            continue
    out.append(line)

if in_touchpad:
    flush_missing()

with open(path, "w", encoding="utf-8") as f:
    f.write("\n".join(out) + "\n")
PY
    else
        install_file_if_changed "$src" "$dst"
    fi
}

apply_kwin_settings() {
    local dst="$HOME/.config/kwinrc"
    local src="$CONFIG_SRC/kwinrc"

    if [ ! -f "$dst" ]; then
        install_file_if_changed "$src" "$dst"
        return
    fi

    if ! command -v python3 >/dev/null 2>&1; then
        install_file_if_changed "$src" "$dst"
        return
    fi

    if $DRY_RUN; then
        log "Merging managed KWin settings into $dst..."
        echo "  [dry-run] merge [Effect-diminactive], [Plugins], [Windows], [Xwayland] into $dst"
        return
    fi

    python3 - "$dst" "$src" <<'PY'
import sys, shutil
from datetime import datetime

dst_path, src_path = sys.argv[1], sys.argv[2]
managed_sections = {"[Effect-diminactive]", "[Plugins]", "[Windows]", "[Xwayland]"}

def parse_ini(path):
    sections = {}
    cur = None
    with open(path, "r", encoding="utf-8") as f:
        for line in f.read().splitlines():
            s = line.strip()
            if s.startswith("[") and s.endswith("]"):
                cur = s
                sections.setdefault(cur, {})
            elif cur and "=" in line and not s.startswith("#"):
                k, v = line.split("=", 1)
                sections[cur][k.strip()] = v
    return sections

src_sections = parse_ini(src_path)
updates = {sec: src_sections[sec] for sec in managed_sections if sec in src_sections}

with open(dst_path, "r", encoding="utf-8") as f:
    orig_lines = f.read().splitlines()

out = []
cur = None
seen_keys = {}
seen_sections = set()
changed = False

def flush_section(sec):
    global changed
    if sec in updates:
        for k, v in updates[sec].items():
            if k not in seen_keys.get(sec, set()):
                out.append(f"{k}={v}")
                changed = True

for line in orig_lines:
    s = line.strip()
    if s.startswith("[") and s.endswith("]"):
        if cur is not None:
            flush_section(cur)
        cur = s
        seen_sections.add(cur)
        seen_keys.setdefault(cur, set())
        out.append(line)
        continue
    if cur in updates and "=" in line and not s.startswith("#"):
        k, v = line.split("=", 1)
        ks = k.strip()
        if ks in updates[cur]:
            seen_keys[cur].add(ks)
            if v != updates[cur][ks]:
                out.append(f"{ks}={updates[cur][ks]}")
                changed = True
                continue
    out.append(line)

if cur is not None:
    flush_section(cur)

for sec, kv in updates.items():
    if sec not in seen_sections:
        if out and out[-1] != "":
            out.append("")
        out.append(sec)
        for k, v in kv.items():
            out.append(f"{k}={v}")
        changed = True

if changed:
    bak = f"{dst_path}.bak.{datetime.now().strftime('%Y%m%d%H%M%S')}"
    shutil.copy2(dst_path, bak)
    with open(dst_path, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    print(f"==> Merged KWin settings into {dst_path} (backup -> {bak})")
else:
    print(f"==> Up to date: {dst_path}")
PY
}

kwin_reconfigure() {
    if command -v qdbus6 >/dev/null 2>&1; then
        qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
    elif command -v gdbus >/dev/null 2>&1; then
        gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 || true
    fi
}

reload_win11_kwin_script() {
    command -v gdbus >/dev/null 2>&1 || return 0
    local script_js="$KWINSCRIPT_DEST/win11-window-shortcuts/contents/code/main.js"
    [ -f "$script_js" ] || return 0
    gdbus call --session --dest org.kde.KWin --object-path /Scripting \
        --method org.kde.kwin.Scripting.unloadScript win11-window-shortcuts >/dev/null 2>&1 || true
    sleep 0.2
    gdbus call --session --dest org.kde.KWin --object-path /Scripting \
        --method org.kde.kwin.Scripting.loadScript "$script_js" win11-window-shortcuts >/dev/null 2>&1 || true
    gdbus call --session --dest org.kde.KWin --object-path /Scripting \
        --method org.kde.kwin.Scripting.start >/dev/null 2>&1 || true
    sleep 0.2
}

apply_shortcuts_file_merge() {
    local dst="$HOME/.config/kglobalshortcutsrc"

    if [ ! -f "$dst" ]; then
        install_file_if_changed "$CONFIG_SRC/kglobalshortcutsrc" "$dst"
        return
    fi

    if ! command -v python3 >/dev/null 2>&1; then
        install_file_if_changed "$CONFIG_SRC/kglobalshortcutsrc" "$dst"
        return
    fi

    if $DRY_RUN; then
        log "Merging managed Windows 11 shortcuts into $dst..."
        echo "  [dry-run] merge [kwin] and [services] Windows 11 shortcuts into $dst"
        return
    fi

    python3 - "$dst" <<'PY'
import sys, shutil
from datetime import datetime

dst_path = sys.argv[1]

UPDATES = {
    "[kwin]": {
        "Edit Tiles": "Meta+T\\tMeta+Z,Meta+T,Toggle Tiles Editor",
        "MinimizeAll": "Meta+M,none,Minimize all windows",
        "Overview": "Meta+W\\tMeta+Tab,Meta+W,Toggle Overview",
        "Walk Through Windows": "Alt+Tab,Alt+Tab\\tMeta+Tab,Walk Through Windows",
        "Walk Through Windows (Reverse)": "Alt+Shift+Tab,Alt+Shift+Tab\\tMeta+Shift+Tab,Walk Through Windows (Reverse)",
        "Win11CloseDesktop": "Meta+Ctrl+F4,none,Windows 11: Close Current Virtual Desktop",
        "Win11CreateDesktop": "Meta+Ctrl+D,none,Windows 11: Create Virtual Desktop",
        "Win11WindowDown": "Meta+Down,none,Windows 11: Restore\\\\, Snap Down\\\\, or Minimize",
        "Win11WindowShiftDown": "Meta+Shift+Down,none,Windows 11: Restore Vertically or Minimize",
        "Win11WindowUp": "Meta+Up,none,Windows 11: Maximize or Snap Up",
        "Window Maximize Vertical": "Meta+Shift+Up,none,Maximize Window Vertically",
        "Window Quick Tile Bottom": "none,Meta+Down,Quick Tile Window to the Bottom",
        "Window Quick Tile Top": "none,Meta+Up,Quick Tile Window to the Top",
    },
    "[services][btop.desktop]": {
        "_launch": "Ctrl+Shift+Esc",
    },
    "[services][kitty.desktop]": {
        "_launch": "Ctrl+Alt+T",
    },
    "[services][org.kde.konsole.desktop]": {
        "_launch": "none",
    },
    "[services][org.kde.krunner.desktop]": {
        "_launch": "Alt+Space\\tAlt+F2\\tSearch\\tMeta+R",
    },
    "[services][org.kde.spectacle.desktop]": {
        "RecordRegion": "Meta+Shift+R",
        "RectangularRegionScreenShot": "Meta+Shift+S\\tMeta+Shift+Print",
        "_launch": "Print",
    },
}

with open(dst_path, "r", encoding="utf-8") as f:
    orig_lines = f.read().splitlines()

out = []
cur = None
seen_keys = {}
seen_sections = set()
changed = False

def flush_section(sec):
    global changed
    if sec in UPDATES:
        for k, v in UPDATES[sec].items():
            if k not in seen_keys.get(sec, set()):
                out.append(f"{k}={v}")
                changed = True

for line in orig_lines:
    s = line.strip()
    if s.startswith("[") and s.endswith("]"):
        if cur is not None:
            flush_section(cur)
        cur = s
        seen_sections.add(cur)
        seen_keys.setdefault(cur, set())
        out.append(line)
        continue
    if cur in UPDATES and "=" in line:
        k, v = line.split("=", 1)
        ks = k.strip()
        if ks in UPDATES[cur]:
            seen_keys[cur].add(ks)
            if v != UPDATES[cur][ks]:
                out.append(f"{ks}={UPDATES[cur][ks]}")
                changed = True
                continue
    out.append(line)

if cur is not None:
    flush_section(cur)

for sec, kv in UPDATES.items():
    if sec not in seen_sections:
        if out and out[-1] != "":
            out.append("")
        out.append(sec)
        for k, v in kv.items():
            out.append(f"{k}={v}")
        changed = True

if changed:
    bak = f"{dst_path}.bak.{datetime.now().strftime('%Y%m%d%H%M%S')}"
    shutil.copy2(dst_path, bak)
    with open(dst_path, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    print(f"==> Merged shortcuts into {dst_path} (backup -> {bak})")
else:
    print(f"==> Up to date: {dst_path}")
PY
}

apply_shortcuts_live() {
    command -v gdbus >/dev/null 2>&1 || return 1
    command -v python3 >/dev/null 2>&1 || return 1
    gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method org.kde.KGlobalAccel.allComponents >/dev/null 2>&1 || return 1

    log "Applying Windows 11 shortcuts live via KGlobalAccel D-Bus..."
    python3 - <<'PY'
import subprocess

SHIFT = 0x02000000
CTRL  = 0x04000000
ALT   = 0x08000000
META  = 0x10000000

ESC   = 0x01000000
TAB   = 0x01000001
PRINT = 0x01000009
UP    = 0x01000013
DOWN  = 0x01000015
F2    = 0x01000031
F4    = 0x01000033
SPACE = 0x20
SEARCH = 0x01000092

def set_shortcut(component, action, comp_friendly, act_friendly, keys):
    arr = "@ai []" if not keys else str(keys)
    try:
        subprocess.check_call([
            'gdbus', 'call', '--session',
            '--dest', 'org.kde.kglobalaccel',
            '--object-path', '/kglobalaccel',
            '--method', 'org.kde.KGlobalAccel.setForeignShortcut',
            f"['{component}', '{action}', '{comp_friendly}', '{act_friendly}']",
            arr,
        ], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return True
    except subprocess.CalledProcessError:
        return False

# 1. Clear conflicting bindings first
clear_first = [
    ('kwin', 'Window Quick Tile Top', 'KWin', 'Quick Tile Window to the Top', []),
    ('kwin', 'Window Quick Tile Bottom', 'KWin', 'Quick Tile Window to the Bottom', []),
    ('kwin', 'Walk Through Windows', 'KWin', 'Walk Through Windows', [ALT | TAB]),
    ('kwin', 'Walk Through Windows (Reverse)', 'KWin', 'Walk Through Windows (Reverse)', [ALT | SHIFT | TAB]),
    ('org.kde.spectacle.desktop', 'RecordRegion', 'Spectacle', 'Start/Stop Region Recording', [META | SHIFT | ord('R')]),
    ('org.kde.spectacle.desktop', '_launch', 'Spectacle', 'Spectacle', [PRINT]),
    ('org.kde.konsole.desktop', '_launch', 'Konsole', 'Konsole', []),
]

# 2. Apply Windows 11 & app bindings
apply_list = [
    ('kwin', 'Win11WindowUp', 'KWin', 'Windows 11: Maximize or Snap Up', [META | UP]),
    ('kwin', 'Win11WindowDown', 'KWin', 'Windows 11: Restore, Snap Down, or Minimize', [META | DOWN]),
    ('kwin', 'Win11WindowShiftDown', 'KWin', 'Windows 11: Restore Vertically or Minimize', [META | SHIFT | DOWN]),
    ('kwin', 'Win11CreateDesktop', 'KWin', 'Windows 11: Create Virtual Desktop', [META | CTRL | ord('D')]),
    ('kwin', 'Win11CloseDesktop', 'KWin', 'Windows 11: Close Current Virtual Desktop', [META | CTRL | F4]),
    ('kwin', 'Window Maximize Vertical', 'KWin', 'Maximize Window Vertically', [META | SHIFT | UP]),
    ('kwin', 'Overview', 'KWin', 'Toggle Overview', [META | TAB, META | ord('W')]),
    ('kwin', 'MinimizeAll', 'KWin', 'Minimize all windows', [META | ord('M')]),
    ('kwin', 'Edit Tiles', 'KWin', 'Toggle Tiles Editor', [META | ord('T'), META | ord('Z')]),
    ('org.kde.krunner.desktop', '_launch', 'KRunner', 'KRunner', [ALT | SPACE, ALT | F2, SEARCH, META | ord('R')]),
    ('org.kde.spectacle.desktop', 'RectangularRegionScreenShot', 'Spectacle', 'Capture Rectangular Region', [META | SHIFT | ord('S'), META | SHIFT | PRINT]),
    ('kitty.desktop', '_launch', 'kitty', 'kitty', [CTRL | ALT | ord('T')]),
    ('btop.desktop', '_launch', 'btop++', 'btop++', [CTRL | SHIFT | ESC]),
]

missing = False
for item in clear_first + apply_list:
    ok = set_shortcut(*item)
    if not ok:
        print(f"  [warn] skipped unavailable shortcut target: {item[0]}:{item[1]}")
        missing = True

if missing:
    raise SystemExit(1)
PY
}

remove_duplicate_kickoff() {
    command -v gdbus >/dev/null 2>&1 || return 0
    gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
        --method org.kde.PlasmaShell.evaluateScript '
var p = panels();
for (var i = 0; i < p.length; i++) {
  var ws = p[i].widgets();
  var hasAndromeda = false;
  for (var j = 0; j < ws.length; j++) {
    if (ws[j].type === "AndromedaLauncher") { hasAndromeda = true; break; }
  }
  if (!hasAndromeda) continue;
  for (var j = 0; j < ws.length; j++) {
    if (ws[j].type === "org.kde.plasma.kickoff") { ws[j].remove(); }
  }
}
' >/dev/null 2>&1 || true
}

preserve_live_activity_id() {
    local rendered="$1"
    local dst="$2"
    [ -f "$dst" ] || return 0
    local live_id
    live_id="$(awk '/^\[Containments\]\[1\]$/{in_c1=1; next} /^\[/{in_c1=0} in_c1 && /^activityId=/{sub(/^activityId=/,""); print; exit}' "$dst")"
    [ -n "$live_id" ] || return 0
    local tmp
    tmp="$(mktemp)"
    awk -v id="$live_id" '
        /^\[Containments\]\[1\]$/{in_c1=1; print; next}
        /^\[/{in_c1=0}
        in_c1 && /^activityId=/{print "activityId=" id; next}
        {print}
    ' "$rendered" > "$tmp"
    mv "$tmp" "$rendered"
}

wait_for_plasmashell() {
    command -v gdbus >/dev/null 2>&1 || return 0
    local i
    for i in $(seq 1 20); do
        if gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
            --method org.freedesktop.DBus.Peer.Ping >/dev/null 2>&1; then
            return 0
        fi
        sleep 0.5
    done
    return 1
}

is_kde_session() {
    case ":${XDG_CURRENT_DESKTOP:-}:" in
        *:KDE:*) return 0 ;;
        *)       return 1 ;;
    esac
}

plasmalogin_conf_matches() {
    local expected_uri="$1"
    [ -f /etc/plasmalogin.conf ] || return 1
    command -v kreadconfig6 >/dev/null 2>&1 || return 1
    local cur_plugin cur_img cur_preview
    cur_plugin="$(kreadconfig6 --file /etc/plasmalogin.conf --group Greeter --key WallpaperPlugin 2>/dev/null || true)"
    cur_img="$(kreadconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image 2>/dev/null || true)"
    cur_preview="$(kreadconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key PreviewImage 2>/dev/null || true)"
    [ "$cur_plugin" = "org.kde.image" ] && [ "$cur_img" = "$expected_uri" ] && [ "$cur_preview" = "$expected_uri" ]
}

# Return codes: 0 = updated, 1 = failed/cancelled, 2 = not applicable, 3 = already synced
apply_plasmalogin_wallpaper() {
    local lock_wp="$1"
    [ -f "$lock_wp" ] || return 2
    if [ ! -e /usr/bin/plasmalogin ] && [ ! -f /etc/plasmalogin.conf ]; then
        return 2
    fi
    command -v kwriteconfig6 >/dev/null 2>&1 || return 2
    command -v sudo >/dev/null 2>&1 || return 2

    local login_dir="/var/lib/plasmalogin/wallpapers"
    local login_wp="$login_dir/$(basename "$lock_wp")"
    local expected_uri="file://$login_wp"

    if plasmalogin_conf_matches "$expected_uri"; then
        if $DRY_RUN; then
            echo "  [dry-run] login screen wallpaper already set to $expected_uri (skip sudo)"
            return 3
        fi
        if ! sudo -n true >/dev/null 2>&1 || sudo -n test -s "$login_wp" >/dev/null 2>&1; then
            log "Plasma Login screen wallpaper already set to $(basename "$lock_wp")."
            return 3
        fi
    fi

    if $DRY_RUN; then
        echo "  [dry-run] sudo install $lock_wp -> $login_wp"
        echo "  [dry-run] sudo set /etc/plasmalogin.conf Image & PreviewImage -> $expected_uri"
        return 0
    fi

    local cur_img=""
    if command -v kreadconfig6 >/dev/null 2>&1 && [ -f /etc/plasmalogin.conf ]; then
        cur_img="$(kreadconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image 2>/dev/null || true)"
        cur_img="$(basename "${cur_img#file://}")"
    fi

    if [ ! -t 0 ] && ! sudo -n true >/dev/null 2>&1; then
        warn "Skipped login screen wallpaper (non-interactive shell; sudo requires a password)."
        [ -n "$cur_img" ] && warn "Login screen is still set to '$cur_img'. Re-run in a terminal to sync."
        return 1
    fi

    log "Syncing Plasma Login screen wallpaper to $(basename "$lock_wp") (sudo required)..."
    if sudo -p "[sudo] Password for %p (update login screen wallpaper): " sh -c '
        set -e
        lock_wp="$1"
        login_dir="$2"
        login_wp="$3"
        expected_uri="file://$login_wp"
        install -d -o plasmalogin -g plasmalogin -m 0755 "$login_dir"
        install -o plasmalogin -g plasmalogin -m 0644 "$lock_wp" "$login_wp"
        find "$login_dir" -maxdepth 1 -type f -name "*-lock.*" ! -path "$login_wp" -delete
        kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --key WallpaperPlugin "org.kde.image"
        kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "$expected_uri"
        kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key PreviewImage "$expected_uri"
        chmod 0644 /etc/plasmalogin.conf
        if command -v restorecon >/dev/null 2>&1; then
            restorecon -F /etc/plasmalogin.conf "$login_dir" "$login_wp" >/dev/null 2>&1 || true
        fi
    ' _ "$lock_wp" "$login_dir" "$login_wp"; then
        return 0
    fi

    warn "Login screen wallpaper was NOT updated${cur_img:+ (still set to '$cur_img')}."
    return 1
}

install_inputactions() {
    if command -v inputactions >/dev/null 2>&1 && (
        [ -f /usr/lib64/qt6/plugins/kwin/effects/plugins/kwin_gestures.so ] ||
        [ -f /usr/lib/qt6/plugins/kwin/effects/plugins/kwin_gestures.so ] ||
        [ -f /usr/lib/x86_64-linux-gnu/qt6/plugins/kwin/effects/plugins/kwin_gestures.so ]
    ); then
        log "InputActions KWin plugin already installed."
        return 0
    fi

    log "Installing InputActions (latest stable) for KWin Wayland..."

    if $DO_PACKAGES; then
        if command -v dnf >/dev/null 2>&1; then
            run sudo dnf install -y \
                git cmake extra-cmake-modules gcc-g++ qt6-qtbase-devel kwin-devel \
                kf6-ki18n-devel kf6-kguiaddons-devel kf6-kcmutils-devel kf6-kconfigwidgets-devel \
                qt6-qtbase qt6-qtdeclarative-devel kf6-kguiaddons kf6-ki18n wayland-devel \
                yaml-cpp yaml-cpp-devel libepoxy-devel libevdev libevdev-devel libdrm-devel \
                cli11-devel layer-shell-qt-devel
        elif command -v pacman >/dev/null 2>&1; then
            run sudo pacman -Sy --needed --noconfirm \
                base-devel git extra-cmake-modules qt6-declarative qt6-tools kwin \
                yaml-cpp libevdev cli11 vulkan-headers layer-shell-qt
        elif command -v apt-get >/dev/null 2>&1; then
            run sudo apt-get update
            run sudo apt-get install -y \
                git cmake g++ extra-cmake-modules qt6-declarative-dev qt6-tools-dev \
                kwin-wayland kwin-dev libkf6configwidgets-dev gettext libkf6kcmutils-dev \
                libyaml-cpp-dev libxkbcommon-dev pkg-config libevdev-dev libdrm-dev \
                libcli11-dev liblayershellqtinterface-dev
        elif command -v zypper >/dev/null 2>&1; then
            run sudo zypper --non-interactive install \
                git cmake-full gcc-c++ kf6-extra-cmake-modules kf6-kguiaddons-devel \
                kf6-kconfigwidgets-devel kf6-ki18n-devel kf6-kcmutils-devel qt6-declarative-devel \
                "cmake(KF6I18n)" "cmake(KF6KCMUtils)" "cmake(KF6WindowSystem)" \
                "cmake(Qt6Core)" "cmake(Qt6DBus)" "cmake(Qt6OpenGLWidgets)" \
                "cmake(Qt6Quick)" "cmake(Qt6Widgets)" \
                libepoxy-devel kwin6-devel yaml-cpp-devel libxkbcommon-devel \
                libevdev-devel cli11-devel "cmake(LayerShellQt)"
        else
            warn "Unsupported package manager; install InputActions build dependencies manually first."
        fi
    fi

    if $DRY_RUN; then
        echo "  [dry-run] download InputActions/installer -> run --ctl --kwin --overlay --latest-stable"
        echo "  [dry-run] remove temporary installer script & ~/.local/share/inputactions-installer"
        return 0
    fi

    local tmp_installer rc=0
    tmp_installer="$(mktemp /tmp/inputactions-installer-XXXXXX.sh)"
    (
        set -euo pipefail
        curl -fsSL -o "$tmp_installer" "https://raw.githubusercontent.com/InputActions/installer/refs/heads/main/install.sh"
        bash "$tmp_installer" --ctl --kwin --overlay --latest-stable
    ) || rc=$?
    rm -f "$tmp_installer"
    rm -rf "$HOME/.local/share/inputactions-installer"
    return "$rc"
}

do_install() {
    if $DO_INPUTACTIONS; then
        if ! install_inputactions; then
            warn "InputActions plugin build/install failed; continuing with remaining KDE setup."
            warn "You can retry later with: ./kde/setup-kde.sh (or skip with --no-inputactions)."
        fi
    fi

    log "Installing KDE wallpapers to $WALLPAPER_DEST..."
    run mkdir -p "$WALLPAPER_DEST"
    for img in "$WALLPAPER_SRC"/*; do
        [ -f "$img" ] || continue
        install_file_if_changed "$img" "$WALLPAPER_DEST/$(basename "$img")"
    done
    if [ -d "$WALLPAPER_SRC/themes" ]; then
        run mkdir -p "$WALLPAPER_DEST/themes"
        for img in "$WALLPAPER_SRC/themes"/*; do
            [ -f "$img" ] || continue
            install_file_if_changed "$img" "$WALLPAPER_DEST/themes/$(basename "$img")"
        done
    fi

    log "Installing custom KDE plasmoids to $PLASMOID_DEST..."
    run mkdir -p "$PLASMOID_DEST"
    for widget in "$PLASMOID_SRC"/*; do
        [ -d "$widget" ] || continue
        local name
        name="$(basename "$widget")"
        if $DRY_RUN; then
            echo "  [dry-run] copy plasmoid $name -> $PLASMOID_DEST/$name"
        else
            rm -rf "$PLASMOID_DEST/$name"
            cp -a "$widget" "$PLASMOID_DEST/$name"
        fi
    done

    if [ -d "$KWINSCRIPT_SRC" ]; then
        log "Installing custom KWin scripts to $KWINSCRIPT_DEST..."
        run mkdir -p "$KWINSCRIPT_DEST"
        for script in "$KWINSCRIPT_SRC"/*; do
            [ -d "$script" ] || continue
            local name
            name="$(basename "$script")"
            if $DRY_RUN; then
                echo "  [dry-run] copy KWin script $name -> $KWINSCRIPT_DEST/$name"
            else
                rm -rf "$KWINSCRIPT_DEST/$name"
                cp -a "$script" "$KWINSCRIPT_DEST/$name"
            fi
        done
    fi

    if [ -d "$INPUTACTIONS_SRC" ]; then
        log "Installing InputActions touchpad gesture config & helper..."
        if [ -f "$INPUTACTIONS_SRC/config.yaml" ]; then
            install_file_if_changed "$INPUTACTIONS_SRC/config.yaml" "$INPUTACTIONS_CFG_DEST"
        fi
        if [ -f "$INPUTACTIONS_SRC/win11-vertical-swipe" ]; then
            install_file_if_changed "$INPUTACTIONS_SRC/win11-vertical-swipe" "$INPUTACTIONS_SCRIPT_DEST"
            run chmod +x "$INPUTACTIONS_SCRIPT_DEST"
        fi
    fi

    if [ -d "$APPS_SRC" ]; then
        log "Installing desktop shortcut entries to $APPS_DEST..."
        run mkdir -p "$APPS_DEST"
        for entry in "$APPS_SRC"/*.desktop; do
            [ -f "$entry" ] || continue
            install_file_if_changed "$entry" "$APPS_DEST/$(basename "$entry")"
        done
    fi

    log "Installing KDE & GTK configuration files..."
    local entry src_name dst_path
    for entry in "${CONFIG_MAP[@]}"; do
        src_name="${entry%%:*}"
        dst_path="$HOME/${entry#*:}"
        install_file_if_changed "$CONFIG_SRC/$src_name" "$dst_path"
    done

    local active_theme="fauna"
    if [ -f "$HOME/.config/dotfiles-theme/current" ]; then
        active_theme="$(tr -d '[:space:]' < "$HOME/.config/dotfiles-theme/current")"
    fi
    local desk_wp="$WALLPAPER_DEST/themes/${active_theme}-desktop.webp"
    local lock_wp="$WALLPAPER_DEST/themes/${active_theme}-lock.webp"

    local restarted_plasma=false
    for entry in "${TEMPLATED_MAP[@]}"; do
        src_name="${entry%%:*}"
        dst_path="$HOME/${entry#*:}"
        if $DRY_RUN; then
            echo "  [dry-run] render $CONFIG_SRC/$src_name (theme: $active_theme) -> $dst_path"
        else
            local tmp
            tmp="$(mktemp)"
            sed "s|__WALLPAPER_DIR__|$WALLPAPER_DEST|g" "$CONFIG_SRC/$src_name" > "$tmp"
            if [ -f "$desk_wp" ] && [ "$src_name" = "plasma-org.kde.plasma.desktop-appletsrc" ]; then
                sed -i "s|themes/fauna-desktop\.webp|themes/${active_theme}-desktop.webp|g" "$tmp"
            elif [ -f "$lock_wp" ] && [ "$src_name" = "kscreenlockerrc" ]; then
                sed -i "s|themes/fauna-lock\.webp|themes/${active_theme}-lock.webp|g" "$tmp"
            fi
            if [ "$src_name" = "plasma-org.kde.plasma.desktop-appletsrc" ]; then
                preserve_live_activity_id "$tmp" "$dst_path"
                # Stop plasmashell before replacing appletsrc so its in-memory
                # panel (including default Kickoff) cannot overwrite the file.
                if is_kde_session && command -v systemctl >/dev/null 2>&1 \
                    && ! { [ -f "$dst_path" ] && cmp -s "$tmp" "$dst_path"; } \
                    && systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
                    log "Stopping plasmashell while updating panel layout..."
                    systemctl --user stop plasma-plasmashell.service >/dev/null 2>&1 || true
                    restarted_plasma=true
                fi
            fi
            install_file_if_changed "$tmp" "$dst_path"
            rm -f "$tmp"
        fi
    done

    apply_kwin_settings
    apply_touchpad_settings

    if [ -f "$CONFIG_SRC/gtk-dconf.ini" ] && command -v dconf >/dev/null 2>&1; then
        log "Applying GTK/GNOME dconf preferences..."
        if $DRY_RUN; then
            echo "  [dry-run] dconf load /org/gnome/desktop/ < $CONFIG_SRC/gtk-dconf.ini"
        else
            dconf load /org/gnome/desktop/ < "$CONFIG_SRC/gtk-dconf.ini"
        fi
    fi

    if ! $DRY_RUN && is_kde_session; then
        if $restarted_plasma; then
            log "Restarting plasmashell..."
            systemctl --user start plasma-plasmashell.service >/dev/null 2>&1 || true
            wait_for_plasmashell || warn "plasmashell took longer than expected to come back on D-Bus."
        fi
        if command -v kbuildsycoca6 >/dev/null 2>&1; then
            kbuildsycoca6 >/dev/null 2>&1 || true
            sleep 0.5
        fi
        kwin_reconfigure
        reload_win11_kwin_script
        if command -v inputactions >/dev/null 2>&1; then
            if command -v gdbus >/dev/null 2>&1; then
                gdbus call --session --dest org.kde.KWin --object-path /Effects \
                    --method org.kde.kwin.Effects.loadEffect kwin_gestures >/dev/null 2>&1 || true
            fi
            inputactions config reload >/dev/null 2>&1 || true
        fi
        if ! apply_shortcuts_live; then
            apply_shortcuts_file_merge
        fi
        remove_duplicate_kickoff
        if command -v plasma-apply-wallpaperimage >/dev/null 2>&1 && [ -f "$desk_wp" ]; then
            if ! plasma-apply-wallpaperimage "$desk_wp" >/dev/null 2>&1; then
                warn "Could not apply desktop wallpaper live: $desk_wp"
            fi
        fi
        if command -v kwriteconfig6 >/dev/null 2>&1 && [ -f "$lock_wp" ]; then
            kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$lock_wp" || true
            kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key PreviewImage "file://$lock_wp" || true
        fi
        apply_plasmalogin_wallpaper "$lock_wp" || true
        if [ -x "$KDE_DIR/../themes/apply-theme.sh" ]; then
            "$KDE_DIR/../themes/apply-theme.sh" "$active_theme" --no-wallpaper || warn "Could not apply active theme '$active_theme' to KDE colors/launcher."
        fi
        log "KDE config and shortcuts applied live. Log out and back in to reload panel/applet theme changes."
    else
        apply_shortcuts_file_merge
        if $DRY_RUN && is_kde_session; then
            apply_plasmalogin_wallpaper "$lock_wp" || true
        fi
        log "KDE config installed."
    fi
}

do_save() {
    log "Snapshotting live KDE settings into $KDE_DIR..."
    mkdir -p "$CONFIG_SRC" "$PLASMOID_SRC" "$KWINSCRIPT_SRC" "$WALLPAPER_SRC"

    local entry src_name dst_path
    for entry in "${CONFIG_MAP[@]}"; do
        src_name="${entry%%:*}"
        dst_path="$HOME/${entry#*:}"
        if [ "$src_name" = "kdeglobals" ] && command -v kreadconfig6 >/dev/null 2>&1; then
            local live_scheme=""
            live_scheme="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme 2>/dev/null || true)"
            if [[ "$live_scheme" == Hololive-* ]]; then
                log "Skipping kdeglobals snapshot (active scheme '$live_scheme' is generated by apply-theme.sh; keeping Breeze Dark baseline)."
                continue
            fi
        fi
        if [ -f "$dst_path" ]; then
            cp "$dst_path" "$CONFIG_SRC/$src_name"
        fi
    done

    for f in kwinrc kglobalshortcutsrc kcminputrc; do
        if [ -f "$HOME/.config/$f" ]; then
            cp "$HOME/.config/$f" "$CONFIG_SRC/$f"
        fi
    done

    if command -v dconf >/dev/null 2>&1; then
        dconf dump /org/gnome/desktop/ > "$CONFIG_SRC/gtk-dconf.ini"
    fi

    for entry in "${TEMPLATED_MAP[@]}"; do
        src_name="${entry%%:*}"
        dst_path="$HOME/${entry#*:}"
        if [ -f "$dst_path" ]; then
            sed -e "s|$WALLPAPER_DEST|__WALLPAPER_DIR__|g" \
                -e "s|$HOME/Pictures|__WALLPAPER_DIR__|g" \
                "$dst_path" > "$CONFIG_SRC/$src_name"
        fi
    done

    if [ -d "$PLASMOID_DEST" ]; then
        rm -rf "${PLASMOID_SRC:?}"/*
        for widget in "$PLASMOID_DEST"/*; do
            [ -d "$widget" ] || continue
            case "$(basename "$widget")" in
                org.thinkpad.plasma.*) continue ;;
            esac
            cp -a "$widget" "$PLASMOID_SRC"/
        done
    fi

    if [ -d "$KWINSCRIPT_DEST" ]; then
        rm -rf "${KWINSCRIPT_SRC:?}"/*
        for script in "$KWINSCRIPT_DEST"/*; do
            [ -d "$script" ] || continue
            cp -a "$script" "$KWINSCRIPT_SRC"/
        done
    fi

    if [ -f "$INPUTACTIONS_CFG_DEST" ] || [ -f "$INPUTACTIONS_SCRIPT_DEST" ]; then
        mkdir -p "$INPUTACTIONS_SRC"
        if [ -f "$INPUTACTIONS_CFG_DEST" ]; then
            cp "$INPUTACTIONS_CFG_DEST" "$INPUTACTIONS_SRC/config.yaml"
        fi
        if [ -f "$INPUTACTIONS_SCRIPT_DEST" ]; then
            cp "$INPUTACTIONS_SCRIPT_DEST" "$INPUTACTIONS_SRC/win11-vertical-swipe"
            chmod +x "$INPUTACTIONS_SRC/win11-vertical-swipe"
        fi
    fi

    if [ -d "$APPS_SRC" ]; then
        for entry in "$APPS_SRC"/*.desktop; do
            [ -f "$entry" ] || continue
            local name
            name="$(basename "$entry")"
            if [ -f "$APPS_DEST/$name" ]; then
                cp "$APPS_DEST/$name" "$APPS_SRC/$name"
            fi
        done
    fi

    log "Snapshot complete. Check 'git -C $KDE_DIR/.. status' to review changes."
}

case "$MODE" in
    install) do_install ;;
    save)    do_save ;;
esac
