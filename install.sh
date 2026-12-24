#!/usr/bin/env bash
# =============================================================================
# Hololive VTuber Themes — Cross-Distro Dotfiles Installer
# =============================================================================
# Usage:
#   ./install.sh                  # Standard install (packages + font + symlinks + gdrive + libreoffice + shell)
#   ./install.sh --with-kde       # Also apply KDE Plasma preferences, plasmoids, wallpapers & InputActions
#   ./install.sh --no-inputactions # Skip building InputActions KWin plugin when using --with-kde
#   ./install.sh --with-inputactions # Backwards-compatible alias for --with-kde
#   ./install.sh --with-fancontrol # Also install shared ThinkPad fan control & temp monitor (alias: --with-t480)
#   ./install.sh --with-x270      # Also install shared fan control + ThinkPad X270 extras
#   ./install.sh --links-only     # Only symlink configs (skip packages, font, gdrive, libreoffice, chsh)
#   ./install.sh --no-packages    # Skip package manager installs
#   ./install.sh --no-font        # Skip Nerd Font download
#   ./install.sh --no-gdrive      # Skip Google Drive rclone setup
#   ./install.sh --no-libreoffice # Skip LibreOffice Microsoft 365 Dark theme & defaults
#   ./install.sh --theme <name>   # Select Hololive VTuber theme non-interactively (e.g. suisei, gura, fauna)
#   ./install.sh --no-theme       # Skip interactive Hololive VTuber theme picker
#   ./install.sh --no-shell       # Skip changing default login shell
#   ./install.sh --dry-run        # Preview actions without making changes
#
# One-liner:
#   git clone https://github.com/leonium86/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
# =============================================================================

set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/leonium86/dotfiles.git}"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles}"

DO_PACKAGES=true
DO_FONT=true
DO_LINKS=true
DO_GDRIVE=true
DO_LIBREOFFICE=true
DO_SHELL=true
DO_THEME=true
THEME_CHOICE=""
DO_KDE=false
DO_INPUTACTIONS=false
DO_FANCONTROL=false
DO_X270=false
DRY_RUN=false

while [ "$#" -gt 0 ]; do
    arg="$1"
    case "$arg" in
        --links-only)
            DO_PACKAGES=false
            DO_FONT=false
            DO_GDRIVE=false
            DO_LIBREOFFICE=false
            DO_SHELL=false
            ;;
        --no-packages)     DO_PACKAGES=false ;;
        --no-font)         DO_FONT=false ;;
        --no-gdrive)       DO_GDRIVE=false ;;
        --no-libreoffice)  DO_LIBREOFFICE=false ;;
        --no-shell)        DO_SHELL=false ;;
        --no-theme)        DO_THEME=false ;;
        --theme)
            if [ "$#" -lt 2 ]; then
                echo "Missing value for --theme" >&2
                exit 1
            fi
            THEME_CHOICE="$2"
            shift
            ;;
        --theme=*)         THEME_CHOICE="${arg#*=}" ;;
        --with-kde)          DO_KDE=true; DO_INPUTACTIONS=true ;;
        --with-inputactions) DO_KDE=true; DO_INPUTACTIONS=true ;;
        --no-inputactions)   DO_INPUTACTIONS=false ;;
        --with-fancontrol|--with-t480) DO_FANCONTROL=true ;;
        --with-x270)       DO_X270=true ;;
        --dry-run)         DRY_RUN=true ;;
        -h|--help)
            sed -n '2,24p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
    shift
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

export PATH="$HOME/.local/bin:$PATH"

# -----------------------------------------------------------------------------
# 1. Locate or clone dotfiles directory
# -----------------------------------------------------------------------------
SCRIPT_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/kitty/kitty.conf" ]; then
    DOTFILES_DIR="$SCRIPT_DIR"
elif [ -d "$DOTFILES_DIR/.git" ]; then
    log "Updating existing dotfiles in $DOTFILES_DIR..."
    run git -C "$DOTFILES_DIR" pull --ff-only
else
    log "Cloning $REPO_URL into $DOTFILES_DIR..."
    run git clone "$REPO_URL" "$DOTFILES_DIR"
fi

# -----------------------------------------------------------------------------
# 2. Install packages (auto-detect distro package manager)
# -----------------------------------------------------------------------------
install_packages() {
    local pm=""
    if   has dnf;     then pm="dnf"
    elif has pacman;  then pm="pacman"
    elif has apt-get; then pm="apt"
    elif has zypper;  then pm="zypper"
    else
        warn "Unsupported package manager. Install kitty, fish, git, curl, unzip, fontconfig, bat, btop, fastfetch, fzf, eza, zoxide, starship, rclone, fuse3 manually."
        return
    fi

    log "Detected package manager: $pm"

    case "$pm" in
        dnf)
            run sudo dnf install -y kitty fish git curl unzip fontconfig bat btop fastfetch fzf eza zoxide rclone fuse3 tmux ripgrep fd-find jq git-delta || true
            for pkg in lazygit yazi; do
                run sudo dnf install -y "$pkg" 2>/dev/null || true
            done
            ;;
        pacman)
            run sudo pacman -Sy --needed --noconfirm kitty fish git curl unzip fontconfig bat btop fastfetch fzf eza zoxide starship rclone fuse3 tmux ripgrep fd jq git-delta lazygit yazi
            ;;
        apt)
            run sudo apt-get update
            run sudo apt-get install -y kitty fish git curl unzip fontconfig bat btop fzf rclone fuse3 tmux ripgrep fd-find jq git-delta || true
            for pkg in eza zoxide fastfetch lazygit yazi; do
                run sudo apt-get install -y "$pkg" 2>/dev/null || true
            done
            ;;
        zypper)
            run sudo zypper --non-interactive install kitty fish git curl unzip fontconfig bat btop fastfetch fzf eza zoxide rclone fuse3 tmux ripgrep fd jq git-delta || true
            for pkg in lazygit yazi; do
                run sudo zypper --non-interactive install "$pkg" 2>/dev/null || true
            done
            ;;
    esac

    run mkdir -p "$HOME/.local/bin"

    if ! has starship; then
        log "Installing starship into ~/.local/bin..."
        if $DRY_RUN; then
            echo "  [dry-run] curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b $HOME/.local/bin"
        else
            curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin"
        fi
    fi

    if ! has zoxide; then
        log "Installing zoxide into ~/.local/bin..."
        if $DRY_RUN; then
            echo "  [dry-run] curl -fsSL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh"
        else
            curl -fsSL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh
        fi
    fi

    if ! has yazi; then
        local arch target=""
        arch="$(uname -m)"
        case "$arch" in
            x86_64|amd64)   target="x86_64-unknown-linux-gnu" ;;
            aarch64|arm64)  target="aarch64-unknown-linux-gnu" ;;
        esac
        if [ -n "$target" ]; then
            log "Installing yazi (official release) into ~/.local/bin..."
            if $DRY_RUN; then
                echo "  [dry-run] download yazi-${target}.zip -> install yazi & ya into $HOME/.local/bin"
            else
                local tmp_yazi
                tmp_yazi="$(mktemp -d /tmp/yazi-install-XXXXXX)"
                if curl -fsSL -L "https://github.com/sxyazi/yazi/releases/latest/download/yazi-${target}.zip" -o "$tmp_yazi/yazi.zip" \
                    && unzip -oq "$tmp_yazi/yazi.zip" -d "$tmp_yazi"; then
                    install -m 0755 "$tmp_yazi/yazi-${target}/yazi" "$HOME/.local/bin/yazi"
                    install -m 0755 "$tmp_yazi/yazi-${target}/ya" "$HOME/.local/bin/ya"
                else
                    warn "Could not install yazi from GitHub releases; skipping."
                fi
                rm -rf "$tmp_yazi"
            fi
        else
            warn "No prebuilt yazi release mapping for architecture '$arch'; skipping."
        fi
    fi

    if ! has fastfetch; then
        warn "fastfetch was not available in your distro's default repo; Fish will skip it gracefully until installed."
    fi
}

# -----------------------------------------------------------------------------
# 3. Install JetBrainsMono Nerd Font
# -----------------------------------------------------------------------------
install_font() {
    if has fc-list && fc-list : family | grep -i "JetBrainsMono Nerd Font" >/dev/null; then
        log "JetBrainsMono Nerd Font already installed."
        return
    fi

    log "Installing JetBrainsMono Nerd Font to ~/.local/share/fonts/..."
    local font_dir="$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
    local tmp_zip
    tmp_zip="$(mktemp /tmp/JetBrainsMono-XXXXXX.zip)"

    run mkdir -p "$font_dir"
    if $DRY_RUN; then
        echo "  [dry-run] Download JetBrainsMono.zip -> $font_dir && fc-cache -f"
    else
        curl -fsSL -L "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" -o "$tmp_zip"
        unzip -oq "$tmp_zip" -d "$font_dir"
        rm -f "$tmp_zip"
        if has fc-cache; then
            fc-cache -f "$HOME/.local/share/fonts"
        fi
    fi
}

# -----------------------------------------------------------------------------
# 4. Symlink config files (with automatic backup of existing files)
# -----------------------------------------------------------------------------
link_file() {
    local src="$1"
    local dst="$2"

    run mkdir -p "$(dirname "$dst")"

    if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
        log "Already linked: $dst"
        return
    fi

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        local backup="${dst}.bak.$(date +%Y%m%d%H%M%S)"
        log "Backing up existing $dst -> $backup"
        run mv "$dst" "$backup"
    fi

    log "Linking $dst -> $src"
    run ln -s "$src" "$dst"
}

link_configs() {
    link_file "$DOTFILES_DIR/kitty/kitty.conf"             "$HOME/.config/kitty/kitty.conf"
    link_file "$DOTFILES_DIR/fish/config.fish"             "$HOME/.config/fish/config.fish"
    link_file "$DOTFILES_DIR/starship/starship.toml"       "$HOME/.config/starship.toml"
    link_file "$DOTFILES_DIR/fastfetch/config.jsonc"       "$HOME/.config/fastfetch/config.jsonc"
    link_file "$DOTFILES_DIR/bat/config"                   "$HOME/.config/bat/config"
    link_file "$DOTFILES_DIR/btop/btop.conf"               "$HOME/.config/btop/btop.conf"
    link_file "$DOTFILES_DIR/nano/nanorc"                  "$HOME/.config/nano/nanorc"
    link_file "$DOTFILES_DIR/git/gitconfig"                "$HOME/.config/git/config"
    link_file "$DOTFILES_DIR/tmux/tmux.conf"               "$HOME/.config/tmux/tmux.conf"
    link_file "$DOTFILES_DIR/yazi/yazi.toml"               "$HOME/.config/yazi/yazi.toml"
    link_file "$DOTFILES_DIR/gh/config.yml"                "$HOME/.config/gh/config.yml"
}

# -----------------------------------------------------------------------------
# 4b. Select & apply Hololive VTuber color theme
# -----------------------------------------------------------------------------
apply_theme() {
    local theme_script="$DOTFILES_DIR/themes/apply-theme.sh"
    [ -x "$theme_script" ] || return 0

    local theme_args=()
    $DRY_RUN && theme_args+=(--dry-run)
    if [ -n "$THEME_CHOICE" ]; then
        theme_args+=("$THEME_CHOICE")
    elif $DRY_RUN || [ ! -t 0 ]; then
        theme_args+=(fauna)
    fi

    "$theme_script" "${theme_args[@]}"
}

# -----------------------------------------------------------------------------
# 5. Optionally set Fish as default login shell
# -----------------------------------------------------------------------------
set_default_shell() {
    local fish_bin
    fish_bin="$(command -v fish || true)"
    if [ -z "$fish_bin" ]; then
        warn "fish binary not found; skipping chsh."
        return
    fi

    if [ "${SHELL:-}" = "$fish_bin" ]; then
        log "Default shell is already $fish_bin."
        return
    fi

    if [ -f /etc/shells ] && ! grep -qxF "$fish_bin" /etc/shells; then
        log "Adding $fish_bin to /etc/shells..."
        if $DRY_RUN; then
            echo "  [dry-run] echo $fish_bin | sudo tee -a /etc/shells"
        else
            echo "$fish_bin" | sudo tee -a /etc/shells >/dev/null
        fi
    fi

    log "Setting default shell to $fish_bin..."
    run chsh -s "$fish_bin" || warn "Could not change shell automatically; run: chsh -s $fish_bin"
}

# -----------------------------------------------------------------------------
# Execute
# -----------------------------------------------------------------------------
$DO_PACKAGES && install_packages
$DO_FONT     && install_font
$DO_LINKS    && link_configs
$DO_THEME    && apply_theme

if $DO_GDRIVE; then
    if $DRY_RUN; then
        "$DOTFILES_DIR/gdrive/setup-gdrive.sh" --dry-run
    else
        "$DOTFILES_DIR/gdrive/setup-gdrive.sh"
    fi
fi

if $DO_LIBREOFFICE; then
    lo_args=()
    $DO_PACKAGES || lo_args+=(--no-packages)
    $DRY_RUN     && lo_args+=(--dry-run)
    "$DOTFILES_DIR/libreoffice/setup-libreoffice.sh" "${lo_args[@]}"
fi

$DO_SHELL    && set_default_shell

if $DO_KDE; then
    kde_args=()
    $DO_INPUTACTIONS || kde_args+=(--no-inputactions)
    $DO_PACKAGES     || kde_args+=(--no-packages)
    $DRY_RUN         && kde_args+=(--dry-run)
    "$DOTFILES_DIR/kde/setup-kde.sh" "${kde_args[@]}"
fi

if $DO_FANCONTROL && ! $DO_X270; then
    fc_args=()
    $DO_PACKAGES || fc_args+=(--no-packages)
    $DRY_RUN     && fc_args+=(--dry-run)
    "$DOTFILES_DIR/thinkpad/fancontrol/setup-fancontrol.sh" "${fc_args[@]}"
fi

if $DO_X270; then
    x270_args=()
    $DO_PACKAGES || x270_args+=(--no-packages)
    $DRY_RUN     && x270_args+=(--dry-run)
    "$DOTFILES_DIR/thinkpad/x270/setup-x270.sh" "${x270_args[@]}"
fi

log "Done! Restart Kitty (or run 'exec fish') to see your setup."
