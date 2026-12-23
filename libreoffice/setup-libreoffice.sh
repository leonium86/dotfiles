#!/usr/bin/env bash
# =============================================================================
# LibreOffice — Microsoft 365 Dark Theme, Defaults & Google Drive Compatibility
# =============================================================================
# Usage:
#   ./libreoffice/setup-libreoffice.sh                # Install packages/fonts + theme + settings
#   ./libreoffice/setup-libreoffice.sh --no-packages  # Skip distro package installs
#   ./libreoffice/setup-libreoffice.sh --no-fonts     # Skip metric-matched MS Office fonts
#   ./libreoffice/setup-libreoffice.sh --dry-run      # Preview actions without making changes
#   ./libreoffice/setup-libreoffice.sh -h | --help    # Show usage help
#
# What it configures:
#   - Microsoft 365 Dark UI theme (custom .oxt built from libreoffice/theme/)
#   - Tabbed Ribbon UI (notebookbar.ui) across Writer, Calc, Impress & Draw
#   - Colibre Dark SVG icons (auto-falls back if missing on older distros)
#   - Default save formats: .docx, .xlsx, .pptx (no "confirm format" warnings)
#   - Writer default font: Calibri (11pt body/list, 14pt heading via Carlito)
#   - Calc formula syntax: Excel A1 (=Sheet2!A1)
#   - Local 5-minute AutoRecovery & local .bak backups
#   - Google Drive / rclone fixes: disables .~lock.*# files and saves temp files
#     in the local temp directory instead of inside ~/GoogleDrive
# =============================================================================

set -euo pipefail

LO_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_SRC_DIR="$LO_SCRIPT_DIR/theme"
THEME_OUT_DIR="$HOME/.local/share/libreoffice-themes"
THEME_OXT="$THEME_OUT_DIR/Microsoft365Dark.oxt"
LO_USER_DIR="$HOME/.config/libreoffice/4/user"
LO_REG="$LO_USER_DIR/registrymodifications.xcu"

DO_PACKAGES=true
DO_FONTS=true
DRY_RUN=false

for arg in "$@"; do
    case "$arg" in
        --no-packages) DO_PACKAGES=false ;;
        --no-fonts)    DO_FONTS=false ;;
        --dry-run)     DRY_RUN=true ;;
        -h|--help)
            sed -n '2,23p' "$0"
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

has() { command -v "$1" >/dev/null 2>&1; }

# -----------------------------------------------------------------------------
# 1. Install LibreOffice + metric-matched MS Office fonts (optional)
# -----------------------------------------------------------------------------
install_libreoffice_packages() {
    local pm=""
    if   has dnf;     then pm="dnf"
    elif has pacman;  then pm="pacman"
    elif has apt-get; then pm="apt"
    elif has zypper;  then pm="zypper"
    else
        warn "Unsupported package manager. Install LibreOffice and Carlito/Caladea/Liberation fonts manually."
        return
    fi

    local need_lo=false
    if ! has libreoffice || ! has unopkg; then
        need_lo=true
    fi

    local need_fonts=false
    if $DO_FONTS; then
        local families=""
        has fc-list && families="$(fc-list : family 2>/dev/null || true)"
        if ! printf '%s\n' "$families" | grep -qi '^Carlito$' || ! printf '%s\n' "$families" | grep -qi '^Caladea$'; then
            need_fonts=true
        fi
    fi

    if ! $need_lo && ! $need_fonts; then
        log "LibreOffice and metric-matched fonts (Carlito/Caladea) already installed."
        return
    fi

    log "Installing LibreOffice packages/fonts via $pm..."
    case "$pm" in
        dnf)
            local pkgs=()
            $need_lo    && pkgs+=(libreoffice)
            $need_fonts && pkgs+=(google-carlito-fonts google-crosextra-caladea-fonts liberation-sans-fonts liberation-serif-fonts liberation-mono-fonts)
            [ "${#pkgs[@]}" -gt 0 ] && run sudo dnf install -y "${pkgs[@]}" || true
            ;;
        pacman)
            local pkgs=()
            $need_lo    && pkgs+=(libreoffice-fresh)
            $need_fonts && pkgs+=(ttf-carlito ttf-caladea ttf-liberation)
            [ "${#pkgs[@]}" -gt 0 ] && run sudo pacman -Sy --needed --noconfirm "${pkgs[@]}"
            ;;
        apt)
            local pkgs=()
            $need_lo    && pkgs+=(libreoffice libreoffice-style-colibre)
            $need_fonts && pkgs+=(fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation)
            if [ "${#pkgs[@]}" -gt 0 ]; then
                run sudo apt-get update
                run sudo apt-get install -y "${pkgs[@]}" || true
            fi
            ;;
        zypper)
            local pkgs=()
            $need_lo    && pkgs+=(libreoffice)
            $need_fonts && pkgs+=(google-carlito-fonts google-caladea-fonts liberation-fonts)
            [ "${#pkgs[@]}" -gt 0 ] && run sudo zypper --non-interactive install "${pkgs[@]}" || true
            ;;
    esac
}

# -----------------------------------------------------------------------------
# 2. Pick best installed Colibre icon theme
# -----------------------------------------------------------------------------
detect_icon_style() {
    local candidates=("colibre_dark_svg" "colibre_dark" "colibre_svg" "colibre")
    local dirs=(
        "/usr/lib64/libreoffice/share/config"
        "/usr/lib/libreoffice/share/config"
        "/usr/share/libreoffice/share/config"
    )
    for style in "${candidates[@]}"; do
        for d in "${dirs[@]}"; do
            if [ -f "$d/images_${style}.zip" ]; then
                printf "%s" "$style"
                return
            fi
        done
    done
    printf "colibre_dark_svg"
}

# -----------------------------------------------------------------------------
# 3. Build & register Microsoft365Dark.oxt theme extension
# -----------------------------------------------------------------------------
build_and_install_theme() {
    if [ ! -f "$THEME_SRC_DIR/Theme.xcu" ]; then
        warn "Theme source not found at $THEME_SRC_DIR/Theme.xcu; skipping theme extension."
        return
    fi

    log "Building theme extension: $THEME_OXT"
    run mkdir -p "$THEME_OUT_DIR"

    if $DRY_RUN; then
        echo "  [dry-run] zip $THEME_SRC_DIR -> $THEME_OXT"
        echo "  [dry-run] unopkg add --force $THEME_OXT"
        return
    fi

    python3 - "$THEME_SRC_DIR" "$THEME_OXT" <<'PY'
import os, sys, zipfile

src_dir, out_oxt = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out_oxt, "w", zipfile.ZIP_DEFLATED) as zf:
    for root, _, files in os.walk(src_dir):
        for fname in sorted(files):
            full = os.path.join(root, fname)
            arc = os.path.relpath(full, src_dir)
            zf.write(full, arc)
PY

    if has unopkg; then
        log "Registering Microsoft 365 Dark theme extension with unopkg..."
        unopkg add --force "$THEME_OXT" >/dev/null
    else
        warn "unopkg not found; built $THEME_OXT (install it later via Tools -> Extension Manager)."
    fi
}

# -----------------------------------------------------------------------------
# 4. Patch ~/.config/libreoffice/4/user/registrymodifications.xcu
# -----------------------------------------------------------------------------
patch_registry() {
    local icon_style
    icon_style="$(detect_icon_style)"
    log "Applying LibreOffice UI, Microsoft Office defaults & Drive settings (icons: $icon_style)..."

    run mkdir -p "$LO_USER_DIR" "$LO_USER_DIR/backup"

    if $DRY_RUN; then
        echo "  [dry-run] Update $LO_REG (theme, ribbon, .docx/.xlsx/.pptx, Calibri, Excel A1, Drive lock/temp fixes)"
        return
    fi

    if [ -f "$LO_REG" ]; then
        local backup="${LO_REG}.bak.$(date +%Y%m%d%H%M%S)"
        log "Backing up existing $LO_REG -> $backup"
        cp -a "$LO_REG" "$backup"
    fi

    python3 - "$LO_REG" "$icon_style" <<'PY'
import os, re, sys

reg_path, icon_style = sys.argv[1], sys.argv[2]

HEADER = [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<oor:items xmlns:oor="http://openoffice.org/2001/registry" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">',
]
FOOTER = '</oor:items>'

if os.path.isfile(reg_path):
    with open(reg_path, "r", encoding="utf-8") as f:
        lines = f.read().splitlines()
    if not lines or lines[-1].strip() != FOOTER:
        raise RuntimeError(f"Unexpected registrymodifications.xcu format in {reg_path}")
    body = lines[:-1]
else:
    body = list(HEADER)

updates = {
    # Skip first-run wizard on brand-new installs
    ("/org.openoffice.Office.Common/Misc", "FirstRun"): "false",
    # Microsoft 365 Dark UI theme & Fluent ribbon
    ("/org.openoffice.Office.Common/Appearance", "LibreOfficeTheme"): "1",
    ("/org.openoffice.Office.Common/Appearance", "ApplicationAppearance"): "2",
    ("/org.openoffice.Office.Common/Appearance", "UseOnlyWhiteDocBackground"): "true",
    ("/org.openoffice.Office.Common/Misc", "SymbolStyle"): icon_style,
    ("/org.openoffice.Office.Common/Misc", "NotebookbarColorTransparency"): "255",
    ("/org.openoffice.Office.UI/ColorScheme", "CurrentColorScheme"): "Microsoft 365 Dark",
    # Tabbed Ribbon UI across Writer, Calc, Impress & Draw
    ("/org.openoffice.Office.UI.ToolbarMode", "ActiveWriter"): "notebookbar.ui",
    ("/org.openoffice.Office.UI.ToolbarMode", "ActiveCalc"): "notebookbar.ui",
    ("/org.openoffice.Office.UI.ToolbarMode", "ActiveImpress"): "notebookbar.ui",
    ("/org.openoffice.Office.UI.ToolbarMode", "ActiveDraw"): "notebookbar.ui",
    ("/org.openoffice.Office.UI.ToolbarMode/Applications/org.openoffice.Office.UI.ToolbarMode:Application['Writer']", "Active"): "notebookbar.ui",
    ("/org.openoffice.Office.UI.ToolbarMode/Applications/org.openoffice.Office.UI.ToolbarMode:Application['Calc']", "Active"): "notebookbar.ui",
    ("/org.openoffice.Office.UI.ToolbarMode/Applications/org.openoffice.Office.UI.ToolbarMode:Application['Impress']", "Active"): "notebookbar.ui",
    ("/org.openoffice.Office.UI.ToolbarMode/Applications/org.openoffice.Office.UI.ToolbarMode:Application['Draw']", "Active"): "notebookbar.ui",
    # Microsoft 365 default save formats (.docx, .xlsx, .pptx)
    ("/org.openoffice.Setup/Office/Factories/org.openoffice.Setup:Factory['com.sun.star.text.TextDocument']", "ooSetupFactoryDefaultFilter"): "Office Open XML Text",
    ("/org.openoffice.Setup/Office/Factories/org.openoffice.Setup:Factory['com.sun.star.sheet.SpreadsheetDocument']", "ooSetupFactoryDefaultFilter"): "Calc Office Open XML",
    ("/org.openoffice.Setup/Office/Factories/org.openoffice.Setup:Factory['com.sun.star.presentation.PresentationDocument']", "ooSetupFactoryDefaultFilter"): "Impress MS PowerPoint 2007 XML",
    ("/org.openoffice.Office.Common/Save/Document", "WarnAlienFormat"): "false",
    ("/org.openoffice.Office.Common/Save/Document", "CreateBackup"): "true",
    # Local 5-minute AutoRecovery (saves locally; does not spam Google Drive)
    ("/org.openoffice.Office.Recovery/AutoSave", "Enabled"): "true",
    ("/org.openoffice.Office.Recovery/AutoSave", "TimeIntervall"): "5",
    ("/org.openoffice.Office.Recovery/AutoSave", "UserAutoSaveEnabled"): "false",
    # Google Drive / rclone compatibility (no .~lock.*# or .tmp files in Drive)
    ("/org.openoffice.Office.Common/Misc", "UseDocumentOOoLockFile"): "false",
    ("/org.openoffice.Office.Common/Misc", "UseDocumentSystemFileLocking"): "true",
    ("/org.openoffice.Office.Common/Misc", "TempFileNextToLocalFile"): "false",
    # Calc Excel A1 formula syntax (=Sheet2!A1)
    ("/org.openoffice.Office.Calc/Formula/Syntax", "Grammar"): "2",
    # Writer default font: Calibri (metric-matched to Carlito on Linux)
    ("/org.openoffice.Office.Writer/DefaultFont", "Standard"): "Calibri",
    ("/org.openoffice.Office.Writer/DefaultFont", "StandardHeight"): "388",
    ("/org.openoffice.Office.Writer/DefaultFont", "Heading"): "Calibri",
    ("/org.openoffice.Office.Writer/DefaultFont", "HeadingHeight"): "494",
    ("/org.openoffice.Office.Writer/DefaultFont", "List"): "Calibri",
    ("/org.openoffice.Office.Writer/DefaultFont", "ListHeight"): "388",
    ("/org.openoffice.Office.Writer/DefaultFont", "Caption"): "Calibri",
    ("/org.openoffice.Office.Writer/DefaultFont", "Index"): "Calibri",
}

pat = re.compile(r'<item oor:path="([^"]+)"><prop oor:name="([^"]+)"')
kept = []
for line in body:
    m = pat.match(line)
    if m and (m.group(1), m.group(2)) in updates:
        continue
    kept.append(line)

for (p, n), val in updates.items():
    kept.append(f'<item oor:path="{p}"><prop oor:name="{n}" oor:op="fuse"><value>{val}</value></prop></item>')

kept.append(FOOTER)

tmp_path = reg_path + ".tmp"
with open(tmp_path, "w", encoding="utf-8") as f:
    f.write("\n".join(kept) + "\n")
os.chmod(tmp_path, 0o600)
os.replace(tmp_path, reg_path)
PY
}

# -----------------------------------------------------------------------------
# Execute
# -----------------------------------------------------------------------------
$DO_PACKAGES && install_libreoffice_packages

if ! has python3; then
    warn "python3 not found; cannot build theme extension or patch LibreOffice config."
    exit 0
fi

if ! $DRY_RUN && ! has libreoffice; then
    warn "LibreOffice is not installed; skipping theme and config setup."
    exit 0
fi

if ! $DRY_RUN && pgrep -x soffice.bin >/dev/null 2>&1; then
    warn "LibreOffice is currently running (it overwrites config on exit)."
    warn "Close LibreOffice and re-run: $LO_SCRIPT_DIR/setup-libreoffice.sh"
    exit 0
fi

build_and_install_theme
patch_registry

log "LibreOffice Microsoft 365 Dark setup complete!"
