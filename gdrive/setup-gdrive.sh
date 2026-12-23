#!/usr/bin/env bash
# =============================================================================
# Portable Rclone Google Drive Setup (No Credentials Stored in Git)
# =============================================================================
# Usage:
#   ./gdrive/setup-gdrive.sh            # Install units, bookmarks & check auth
#   ./gdrive/setup-gdrive.sh --dry-run  # Preview actions without making changes
#   ./gdrive/setup-gdrive.sh -h|--help  # Show usage help
#
# - Installs systemd user service + path watcher for `gdrive:` -> ~/GoogleDrive
# - Adds "Google Drive" sidebar bookmark to Nautilus (GTK) and Dolphin (KDE)
# - Prompts to sign into Google via browser if `gdrive:` isn't configured yet
#   (or auto-mounts automatically as soon as you run Google auth later)
# =============================================================================

set -euo pipefail

GDRIVE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOUNT_DIR="$HOME/GoogleDrive"
DRY_RUN=false

for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=true ;;
        -h|--help)
            sed -n '2,14p' "$0"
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

# -----------------------------------------------------------------------------
# 1. Install systemd user service + path watcher
# -----------------------------------------------------------------------------
log "Setting up rclone Google Drive mount ($MOUNT_DIR)..."
run mkdir -p "$MOUNT_DIR" "$HOME/.config/systemd/user"
run cp "$GDRIVE_DIR/rclone-gdrive.service" "$HOME/.config/systemd/user/rclone-gdrive.service"
run cp "$GDRIVE_DIR/rclone-gdrive.path"    "$HOME/.config/systemd/user/rclone-gdrive.path"

if ! $DRY_RUN && command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload
    systemctl --user enable rclone-gdrive.service rclone-gdrive.path
fi

# -----------------------------------------------------------------------------
# 2. Add sidebar bookmarks for Nautilus (GTK) & Dolphin (KDE)
# -----------------------------------------------------------------------------
add_gtk_bookmark() {
    local gtk_bookmarks="$HOME/.config/gtk-3.0/bookmarks"
    local entry="file://$MOUNT_DIR Google Drive"

    run mkdir -p "$(dirname "$gtk_bookmarks")"
    if [ -f "$gtk_bookmarks" ] && grep -qF "file://$MOUNT_DIR" "$gtk_bookmarks"; then
        log "Nautilus/GTK bookmark already present."
        return
    fi

    log "Adding Google Drive bookmark for Nautilus/GTK ($gtk_bookmarks)..."
    if $DRY_RUN; then
        echo "  [dry-run] append '$entry' -> $gtk_bookmarks"
    else
        printf '%s\n' "$entry" >> "$gtk_bookmarks"
    fi
}

add_dolphin_bookmark() {
    local xbel="$HOME/.local/share/user-places.xbel"
    if [ ! -f "$xbel" ]; then
        return
    fi
    if grep -qF "file://$MOUNT_DIR" "$xbel"; then
        log "Dolphin Places bookmark already present."
        return
    fi

    log "Adding Google Drive bookmark for Dolphin ($xbel)..."
    if $DRY_RUN; then
        echo "  [dry-run] insert Google Drive bookmark into $xbel"
        return
    fi

    if command -v python3 >/dev/null 2>&1; then
        python3 - "$xbel" "file://$MOUNT_DIR" <<'PY'
import sys, time
import xml.etree.ElementTree as ET

path, href = sys.argv[1], sys.argv[2]
for prefix, uri in [
    ("bookmark", "http://www.freedesktop.org/standards/desktop-bookmarks"),
    ("kdepriv", "http://www.kde.org/kdepriv"),
    ("mime", "http://www.freedesktop.org/standards/shared-mime-info"),
]:
    ET.register_namespace(prefix, uri)

tree = ET.parse(path)
root = tree.getroot()

bm = ET.Element("bookmark", {"href": href})
title = ET.SubElement(bm, "title")
title.text = "Google Drive"
info = ET.SubElement(bm, "info")

m1 = ET.SubElement(info, "metadata", {"owner": "http://freedesktop.org"})
ET.SubElement(m1, "{http://www.freedesktop.org/standards/desktop-bookmarks}icon", {"name": "folder-gdrive"})

m2 = ET.SubElement(info, "metadata", {"owner": "http://www.kde.org"})
bid = ET.SubElement(m2, "ID")
bid.text = f"{int(time.time())}/0"

# Insert right before remote:/ if present, else append
insert_idx = len(root)
for i, child in enumerate(root):
    if child.tag == "bookmark" and child.attrib.get("href") == "remote:/":
        insert_idx = i
        break
root.insert(insert_idx, bm)
ET.indent(tree, space=" ")
tree.write(path, encoding="utf-8", xml_declaration=True)
PY
    else
        warn "python3 not found; add $MOUNT_DIR to Dolphin Places manually if needed."
    fi
}

add_gtk_bookmark
add_dolphin_bookmark

# -----------------------------------------------------------------------------
# 3. Check Google OAuth status (no credentials stored in dotfiles)
# -----------------------------------------------------------------------------
if $DRY_RUN; then
    echo "  [dry-run] check rclone remote 'gdrive:' and start rclone-gdrive.service if authenticated"
    exit 0
fi

if ! command -v rclone >/dev/null 2>&1; then
    warn "rclone is not installed yet; install rclone and run: rclone config create gdrive drive scope=drive"
    exit 0
fi

if rclone listremotes 2>/dev/null | grep -qx "gdrive:"; then
    log "rclone remote 'gdrive:' is already configured. Starting mount..."
    systemctl --user start rclone-gdrive.path
    systemctl --user restart rclone-gdrive.service
else
    log "Google Drive is not logged in yet."
    if [ -r /dev/tty ] && [ -t 1 ]; then
        printf "Sign into Google Drive in your browser now? [y/N] "
        read -r answer < /dev/tty || answer="n"
        if [[ "$answer" =~ ^[Yy]$ ]]; then
            rclone config create gdrive drive scope=drive < /dev/tty
            systemctl --user start rclone-gdrive.path
            systemctl --user start rclone-gdrive.service
            log "Google Drive mounted at $MOUNT_DIR!"
            exit 0
        fi
    fi
    systemctl --user start rclone-gdrive.path || true
    log "To connect Google Drive anytime later, just run:"
    printf "  \033[1;32mrclone config create gdrive drive scope=drive\033[0m\n"
    log "It will mount automatically at ~/GoogleDrive and appear in Dolphin/Nautilus."
fi
