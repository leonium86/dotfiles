#!/usr/bin/env bash
# =============================================================================
# Portable KDE Plasma 6 Preferences & Assets Setup
# =============================================================================
# Usage:
#   ./kde/setup-kde.sh            # Apply saved KDE configs, plasmoids, wallpapers
#   ./kde/setup-kde.sh --save     # Snapshot current live KDE settings back into repo
#   ./kde/setup-kde.sh --dry-run  # Preview install actions without making changes
# =============================================================================

set -euo pipefail

KDE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_SRC="$KDE_DIR/config"
PLASMOID_SRC="$KDE_DIR/plasmoids"
KWINSCRIPT_SRC="$KDE_DIR/kwin-scripts"
WALLPAPER_SRC="$KDE_DIR/wallpapers"

WALLPAPER_DEST="$HOME/.local/share/wallpapers/dotfiles"
PLASMOID_DEST="$HOME/.local/share/plasma/plasmoids"
KWINSCRIPT_DEST="$HOME/.local/share/kwin/scripts"

MODE="install"
DRY_RUN=false

for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=true ;;
        --save)    MODE="save" ;;
        -h|--help)
            sed -n '2,9p' "$0"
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
CONFIG_MAP=(
    "kdeglobals:.config/kdeglobals"
    "kwinrc:.config/kwinrc"
    "dolphinrc:.config/dolphinrc"
    "plasmashellrc:.config/plasmashellrc"
    "kglobalshortcutsrc:.config/kglobalshortcutsrc"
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
    if command -v python3 >/dev/null 2>&1 && grep -qi "TouchPad" "$dst"; then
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
    "PointerAcceleration": "0.400",
    "PointerAccelerationProfile": "1",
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
        in_touchpad = "touchpad" in stripped.lower()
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

do_install() {
    log "Installing KDE wallpapers to $WALLPAPER_DEST..."
    run mkdir -p "$WALLPAPER_DEST"
    for img in "$WALLPAPER_SRC"/*; do
        [ -f "$img" ] || continue
        install_file_if_changed "$img" "$WALLPAPER_DEST/$(basename "$img")"
    done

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

    log "Installing KDE & GTK configuration files..."
    local entry src_name dst_path
    for entry in "${CONFIG_MAP[@]}"; do
        src_name="${entry%%:*}"
        dst_path="$HOME/${entry#*:}"
        install_file_if_changed "$CONFIG_SRC/$src_name" "$dst_path"
    done

    for entry in "${TEMPLATED_MAP[@]}"; do
        src_name="${entry%%:*}"
        dst_path="$HOME/${entry#*:}"
        if $DRY_RUN; then
            echo "  [dry-run] render $CONFIG_SRC/$src_name -> $dst_path"
        else
            local tmp
            tmp="$(mktemp)"
            sed "s|__WALLPAPER_DIR__|$WALLPAPER_DEST|g" "$CONFIG_SRC/$src_name" > "$tmp"
            install_file_if_changed "$tmp" "$dst_path"
            rm -f "$tmp"
        fi
    done

    apply_touchpad_settings

    if [ -f "$CONFIG_SRC/gtk-dconf.ini" ] && command -v dconf >/dev/null 2>&1; then
        log "Applying GTK/GNOME dconf preferences..."
        if $DRY_RUN; then
            echo "  [dry-run] dconf load /org/gnome/desktop/ < $CONFIG_SRC/gtk-dconf.ini"
        else
            dconf load /org/gnome/desktop/ < "$CONFIG_SRC/gtk-dconf.ini"
        fi
    fi

    if ! $DRY_RUN && [ "${XDG_CURRENT_DESKTOP:-}" = "KDE" ]; then
        if command -v plasma-apply-wallpaperimage >/dev/null 2>&1 && [ -f "$WALLPAPER_DEST/1361265.png" ]; then
            plasma-apply-wallpaperimage "$WALLPAPER_DEST/1361265.png" >/dev/null 2>&1 || true
        fi
        if command -v qdbus6 >/dev/null 2>&1; then
            qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
        elif command -v gdbus >/dev/null 2>&1; then
            gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 || true
        fi
        log "KDE config applied. Log out and back in to reload all panel, applet, and shortcut changes."
    else
        log "KDE config installed."
    fi
}

do_save() {
    log "Snapshotting live KDE settings into $KDE_DIR..."
    mkdir -p "$CONFIG_SRC" "$PLASMOID_SRC" "$WALLPAPER_SRC"

    local entry src_name dst_path
    for entry in "${CONFIG_MAP[@]}"; do
        src_name="${entry%%:*}"
        dst_path="$HOME/${entry#*:}"
        if [ -f "$dst_path" ]; then
            cp "$dst_path" "$CONFIG_SRC/$src_name"
        fi
    done

    if [ -f "$HOME/.config/kcminputrc" ]; then
        cp "$HOME/.config/kcminputrc" "$CONFIG_SRC/kcminputrc"
    fi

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
        mkdir -p "$KWINSCRIPT_SRC"
        rm -rf "${KWINSCRIPT_SRC:?}"/*
        for script in "$KWINSCRIPT_DEST"/*; do
            [ -d "$script" ] || continue
            cp -a "$script" "$KWINSCRIPT_SRC"/
        done
    fi

    log "Snapshot complete. Check 'git -C $KDE_DIR/.. status' to review changes."
}

case "$MODE" in
    install) do_install ;;
    save)    do_save ;;
esac
