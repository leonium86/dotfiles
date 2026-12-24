#!/usr/bin/env bash
# =============================================================================
# Hololive VTuber Theme Switcher & Generator
# =============================================================================
# Usage:
#   ./themes/apply-theme.sh                  # Interactive picker with live color swatches
#   ./themes/apply-theme.sh <theme>          # Apply a theme non-interactively
#   ./themes/apply-theme.sh --list           # List all available themes with swatches
#   ./themes/apply-theme.sh --no-wallpaper   # Skip updating KDE desktop, lock & login screen wallpapers
#   ./themes/apply-theme.sh --dry-run <name> # Preview generated target paths
# =============================================================================

set -euo pipefail

THEMES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PALETTES_DIR="$THEMES_DIR/palettes"
OUT_DIR="$HOME/.config/dotfiles-theme"
BTOP_THEME_FILE="$HOME/.config/btop/themes/hololive-active.theme"
YAZI_THEME_FILE="$HOME/.config/yazi/theme.toml"
FASTFETCH_SRC_FILE="$THEMES_DIR/../fastfetch/config.jsonc"
FASTFETCH_THEME_FILE="$OUT_DIR/fastfetch.jsonc"
INSTALLED_WALLPAPER_DIR="$HOME/.local/share/wallpapers/dotfiles/themes"
REPO_WALLPAPER_DIR="$THEMES_DIR/../kde/wallpapers/themes"

# Display order for the interactive menu
THEME_ORDER=(fauna suisei gura calli ina miko pekora kronii)

DRY_RUN=false
DO_WALLPAPER=true
MODE="apply"
CHOSEN=""

for arg in "$@"; do
    case "$arg" in
        --list)         MODE="list" ;;
        --dry-run)      DRY_RUN=true ;;
        --no-wallpaper) DO_WALLPAPER=false ;;
        -h|--help)
            sed -n '2,10p' "$0"
            exit 0
            ;;
        -*)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
        *)
            CHOSEN="$arg"
            ;;
    esac
done

log()  { printf "\033[1;36m==>\033[0m %s\n" "$*"; }
warn() { printf "\033[1;33m[warn]\033[0m %s\n" "$*" >&2; }

hex_to_rgb() {
    local h="${1#\#}"
    printf "%d;%d;%d" "0x${h:0:2}" "0x${h:2:2}" "0x${h:4:2}"
}

swatch() {
    local c
    for c in "$@"; do
        printf "\033[48;2;%sm  \033[0m" "$(hex_to_rgb "$c")"
    done
}

strip_hash() { printf "%s" "${1#\#}"; }

load_palette() {
    local id="$1"
    local file="$PALETTES_DIR/${id}.env"
    if [ ! -f "$file" ]; then
        echo "Unknown theme: '$id'. Run '$0 --list' to see available themes." >&2
        exit 1
    fi
    # shellcheck disable=SC1090
    source "$file"
}

list_themes() {
    local current=""
    [ -f "$OUT_DIR/current" ] && current="$(tr -d '[:space:]' < "$OUT_DIR/current")"
    printf "\n\033[1mAvailable Hololive VTuber Themes:\033[0m\n\n"
    local i=1 id
    for id in "${THEME_ORDER[@]}"; do
        [ -f "$PALETTES_DIR/${id}.env" ] || continue
        (
            load_palette "$id"
            local marker=" "
            [ "$id" = "$current" ] && marker="*"
            printf "  %s %d) %-8s %-19s %-32s " "$marker" "$i" "$id" "$THEME_NAME" "$THEME_SUBTITLE"
            swatch "$BG" "$SURFACE" "$SEL" "$PRIMARY" "$SECONDARY" "$TERTIARY"
            printf "\n"
        )
        i=$((i + 1))
    done
    printf "\n"
}

prompt_theme() {
    list_themes
    local default_id="fauna"
    if [ -f "$OUT_DIR/current" ]; then
        default_id="$(tr -d '[:space:]' < "$OUT_DIR/current")"
    fi

    local reply=""
    printf "Choose a theme [1-%d or name, default: %s]: " "${#THEME_ORDER[@]}" "$default_id"
    read -r reply || reply=""
    reply="${reply#"${reply%%[![:space:]]*}"}"
    reply="${reply%"${reply##*[![:space:]]}"}"

    if [ -z "$reply" ]; then
        CHOSEN="$default_id"
    elif [[ "$reply" =~ ^[0-9]+$ ]] && [ "$reply" -ge 1 ] && [ "$reply" -le "${#THEME_ORDER[@]}" ]; then
        CHOSEN="${THEME_ORDER[$((reply - 1))]}"
    else
        CHOSEN="${reply,,}"
    fi
}

find_wallpaper() {
    local role="$1"
    local dir ext candidate
    for dir in "$INSTALLED_WALLPAPER_DIR" "$REPO_WALLPAPER_DIR"; do
        for ext in webp jpg jpeg png; do
            candidate="$dir/${THEME_ID}-${role}.${ext}"
            if [ -f "$candidate" ]; then
                printf "%s\n" "$candidate"
                return 0
            fi
        done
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
        # Verify the file exists without prompting if sudo credentials are already cached
        if ! sudo -n true >/dev/null 2>&1 || sudo -n test -s "$login_wp" >/dev/null 2>&1; then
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
        [ -n "$cur_img" ] && warn "Login screen is still set to '$cur_img'. Run 'theme $THEME_ID' in a terminal to sync."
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
    warn "Run 'theme $THEME_ID' and enter your sudo password to sync it."
    return 1
}

apply_kde_wallpapers() {
    $DO_WALLPAPER || return 0
    is_kde_session || return 0

    local desktop_wp="" lock_wp=""
    desktop_wp="$(find_wallpaper desktop || true)"
    lock_wp="$(find_wallpaper lock || true)"

    if $DRY_RUN; then
        [ -n "$desktop_wp" ] && echo "  [dry-run] plasma-apply-wallpaperimage $desktop_wp"
        [ -n "$lock_wp" ]    && echo "  [dry-run] set kscreenlockerrc Image & PreviewImage -> file://$lock_wp"
        if [ -n "$lock_wp" ]; then
            apply_plasmalogin_wallpaper "$lock_wp" || true
        fi
        return 0
    fi

    local applied=()
    if [ -n "$desktop_wp" ] && command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
        if plasma-apply-wallpaperimage "$desktop_wp" >/dev/null 2>&1; then
            applied+=("desktop")
        else
            warn "Could not apply desktop wallpaper: $desktop_wp"
        fi
    fi

    if [ -n "$lock_wp" ] && command -v kwriteconfig6 >/dev/null 2>&1; then
        if kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$lock_wp" &&
           kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key PreviewImage "file://$lock_wp"; then
            applied+=("lock screen")
        else
            warn "Could not apply lock screen wallpaper: $lock_wp"
        fi
    fi

    if [ -n "$lock_wp" ]; then
        local login_rc=0
        apply_plasmalogin_wallpaper "$lock_wp" || login_rc=$?
        case "$login_rc" in
            0) applied+=("login screen") ;;
            3) applied+=("login screen (already synced)") ;;
        esac
    fi

    if [ "${#applied[@]}" -gt 0 ]; then
        local joined=""
        case "${#applied[@]}" in
            1) joined="${applied[0]}" ;;
            2) joined="${applied[0]} & ${applied[1]}" ;;
            *)
                local i
                for ((i = 0; i < ${#applied[@]} - 1; i++)); do
                    [ "$i" -gt 0 ] && joined+=", "
                    joined+="${applied[$i]}"
                done
                joined+=" & ${applied[-1]}"
                ;;
        esac
        log "Updated KDE wallpapers ($joined)."
    fi
}

generate_configs() {
    if $DRY_RUN; then
        log "[dry-run] Would apply theme: $THEME_NAME ($THEME_ID) — $THEME_SUBTITLE"
        echo "  [dry-run] write $OUT_DIR/kitty.conf"
        echo "  [dry-run] write $OUT_DIR/theme.fish"
        echo "  [dry-run] write $OUT_DIR/starship.toml"
        echo "  [dry-run] write $OUT_DIR/tmux.conf"
        echo "  [dry-run] write $OUT_DIR/gitconfig"
        echo "  [dry-run] write $OUT_DIR/lazygit.yml"
        echo "  [dry-run] write $FASTFETCH_THEME_FILE"
        echo "  [dry-run] write $OUT_DIR/current"
        echo "  [dry-run] write $BTOP_THEME_FILE"
        echo "  [dry-run] write $YAZI_THEME_FILE"
        apply_kde_wallpapers
        return
    fi

    mkdir -p "$OUT_DIR" "$(dirname "$BTOP_THEME_FILE")" "$(dirname "$YAZI_THEME_FILE")"

    # 1. Kitty terminal colors
    cat > "$OUT_DIR/kitty.conf" <<EOF
# Auto-generated by themes/apply-theme.sh
# Theme: $THEME_NAME ($THEME_SUBTITLE)

active_border_color     $PRIMARY
inactive_border_color   $SURFACE
bell_border_color       $ERR

cursor                  $PRIMARY
cursor_text_color       $BG
url_color               $SECONDARY

active_tab_foreground   $BG
active_tab_background   $PRIMARY
inactive_tab_foreground $MUTED
inactive_tab_background $SURFACE
tab_bar_background      $BG_DARK

background              $BG
foreground              $FG
selection_background    $SEL
selection_foreground    $FG_BRIGHT

color0                  $C0
color1                  $C1
color2                  $C2
color3                  $C3
color4                  $C4
color5                  $C5
color6                  $C6
color7                  $C7

color8                  $C8
color9                  $C9
color10                 $C10
color11                 $C11
color12                 $C12
color13                 $C13
color14                 $C14
color15                 $C15
EOF

    # 2. Fish shell syntax, pager, fzf, starship & lazygit env
    local fn_normal fn_primary fn_secondary fn_tertiary fn_ok fn_warn fn_err fn_muted fn_dim fn_sel fn_surface fn_bright
    fn_normal="$(strip_hash "$FG")"
    fn_primary="$(strip_hash "$PRIMARY")"
    fn_secondary="$(strip_hash "$SECONDARY")"
    fn_tertiary="$(strip_hash "$TERTIARY")"
    fn_ok="$(strip_hash "$OK")"
    fn_warn="$(strip_hash "$WARN")"
    fn_err="$(strip_hash "$ERR")"
    fn_muted="$(strip_hash "$MUTED")"
    fn_dim="$(strip_hash "$DIM")"
    fn_sel="$(strip_hash "$SEL")"
    fn_surface="$(strip_hash "$SURFACE")"
    fn_bright="$(strip_hash "$FG_BRIGHT")"

    cat > "$OUT_DIR/theme.fish" <<EOF
# Auto-generated by themes/apply-theme.sh
# Theme: $THEME_NAME ($THEME_SUBTITLE)

set -gx DOTFILES_THEME "$THEME_ID"
set -gx STARSHIP_CONFIG "\$HOME/.config/dotfiles-theme/starship.toml"
set -gx LG_CONFIG_FILE "\$HOME/.config/dotfiles-theme/lazygit.yml"

if type -q fzf
    set -gx FZF_DEFAULT_OPTS "--color=bg+:$SEL,bg:$BG,spinner:$PRIMARY,hl:$TERTIARY \
--color=fg:$FG,header:$SECONDARY,info:$OK,pointer:$PRIMARY \
--color=marker:$PRIMARY,fg+:$FG_BRIGHT,prompt:$PRIMARY,hl+:$SECONDARY \
--border=rounded --prompt='󰍉 ' --pointer='❯' --marker='✔ '"
end

if status is-interactive
    set -g fish_color_normal $fn_normal
    set -g fish_color_command $fn_primary --bold
    set -g fish_color_keyword $fn_secondary
    set -g fish_color_quote $fn_ok
    set -g fish_color_redirection $(strip_hash "$C4")
    set -g fish_color_end $fn_tertiary
    set -g fish_color_error $fn_err
    set -g fish_color_param $fn_bright
    set -g fish_color_comment $fn_muted
    set -g fish_color_selection --background=$fn_sel
    set -g fish_color_search_match --background=$fn_sel
    set -g fish_color_operator $fn_primary
    set -g fish_color_escape $fn_secondary
    set -g fish_color_autosuggestion $fn_dim
    set -g fish_color_cancel $fn_err
    set -g fish_color_cwd $fn_primary
    set -g fish_color_cwd_root $fn_err --bold
    set -g fish_color_user $fn_ok
    set -g fish_color_host $fn_secondary
    set -g fish_color_host_remote $fn_warn
    set -g fish_color_status $fn_err
    set -g fish_color_history_current --bold --background=$fn_sel
    set -g fish_color_valid_path --underline

    set -g fish_pager_color_progress $fn_primary --background=$fn_surface
    set -g fish_pager_color_prefix $fn_primary --bold --underline
    set -g fish_pager_color_completion $fn_normal
    set -g fish_pager_color_description $fn_ok
    set -g fish_pager_color_selected_background --background=$fn_sel
end

if type -q fastfetch; and test -f "$FASTFETCH_THEME_FILE"
    function fastfetch --wraps=fastfetch
        command fastfetch -c "$FASTFETCH_THEME_FILE" \$argv
    end
end
EOF

    # 3. Starship prompt config
    cat > "$OUT_DIR/starship.toml" <<EOF
# Auto-generated by themes/apply-theme.sh
# Theme: $THEME_NAME ($THEME_SUBTITLE)

add_newline = true
scan_timeout = 10

format = """
\$username\$hostname\$directory\$git_branch\$git_status\$package\$golang\$rust\$nodejs\$python\$cmd_duration
\$character"""

[character]
success_symbol = "[❯](bold fg:$PRIMARY)"
error_symbol   = "[❯](bold fg:$ERR)"
vimcmd_symbol  = "[❮](bold fg:$OK)"

[username]
show_always = false
style_user  = "bold fg:$PRIMARY"
format      = "[\$user](\$style) "

[hostname]
ssh_only = false
style    = "fg:$GRAD_A"
format   = "[\$ssh_symbol\$hostname](\$style) "

[directory]
style             = "bold fg:$SECONDARY"
format            = "[ \$path](\$style) "
truncation_length = 3
truncate_to_repo  = true
truncation_symbol = "…/"

[git_branch]
symbol = "󰘬 "
style  = "bold fg:$TERTIARY"
format = "[\$symbol\$branch](\$style) "

[git_status]
disabled   = false
style      = "fg:$WARN"
format     = "([\$all_status\$ahead_behind](\$style) )"
conflicted = "✖ "
ahead      = "⇡\${count} "
behind     = "⇣\${count} "
diverged   = "⇕⇡\${ahead_count}⇣\${behind_count} "
up_to_date = ""
untracked  = ""
modified   = "● "
staged     = "✓ "
renamed    = "» "
deleted    = "🗑 "

[cmd_duration]
min_time = 2_000
style    = "fg:$WARN"
format   = "[󱐋 \$duration](\$style) "

[nodejs]
disabled = false
symbol   = " "
style    = "fg:$OK"
format   = "[\$symbol(\$version )](\$style)"

[python]
disabled = false
symbol   = "󰌠 "
style    = "fg:$PRIMARY"
format   = "[\$symbol(\$version )](\$style)"

[rust]
disabled = false
symbol   = "󱘗 "
style    = "fg:$TERTIARY"
format   = "[\$symbol(\$version )](\$style)"

[golang]
disabled = false
symbol   = "󰟓 "
style    = "fg:$SECONDARY"
format   = "[\$symbol(\$version )](\$style)"

[package]
disabled = true
EOF

    # 4. btop theme
    cat > "$BTOP_THEME_FILE" <<EOF
# Auto-generated by themes/apply-theme.sh
# Theme: $THEME_NAME ($THEME_SUBTITLE)

theme[main_bg]=""
theme[main_fg]="$FG"
theme[title]="$PRIMARY"
theme[hi_fg]="$SECONDARY"
theme[selected_bg]="$SEL"
theme[selected_fg]="$FG_BRIGHT"
theme[inactive_fg]="$DIM"
theme[graph_text]="$SECONDARY"
theme[proc_misc]="$TERTIARY"

theme[cpu_box]="$SEL"
theme[mem_box]="$SEL"
theme[net_box]="$SEL"
theme[proc_box]="$SEL"
theme[div_line]="$SURFACE"

theme[temp_start]="$OK"
theme[temp_mid]="$WARN"
theme[temp_end]="$ERR"

theme[cpu_start]="$GRAD_A"
theme[cpu_mid]="$GRAD_B"
theme[cpu_end]="$GRAD_C"

theme[free_start]="$GRAD_A"
theme[free_mid]="$GRAD_B"
theme[free_end]="$OK"

theme[cached_start]="$GRAD_ALT_A"
theme[cached_mid]="$GRAD_ALT_B"
theme[cached_end]="$GRAD_ALT_C"

theme[available_start]="$GRAD_ALT_A"
theme[available_mid]="$GRAD_B"
theme[available_end]="$OK"

theme[used_start]="$OK"
theme[used_mid]="$WARN"
theme[used_end]="$ERR"

theme[download_start]="$GRAD_A"
theme[download_mid]="$GRAD_B"
theme[download_end]="$GRAD_C"

theme[upload_start]="$GRAD_ALT_A"
theme[upload_mid]="$GRAD_ALT_B"
theme[upload_end]="$GRAD_ALT_C"

theme[process_start]="$GRAD_A"
theme[process_mid]="$GRAD_B"
theme[process_end]="$GRAD_C"
EOF

    # 5. tmux colors
    cat > "$OUT_DIR/tmux.conf" <<EOF
# Auto-generated by themes/apply-theme.sh
# Theme: $THEME_NAME ($THEME_SUBTITLE)

set -g pane-border-style "fg=$SURFACE"
set -g pane-active-border-style "fg=$PRIMARY"
set -g message-style "bg=$SEL,fg=$FG_BRIGHT"
set -g message-command-style "bg=$SURFACE,fg=$PRIMARY"
set -g mode-style "bg=$SEL,fg=$FG_BRIGHT"

set -g status-style "bg=$BG_DARK,fg=$FG"
set -g status-left "#[bg=$PRIMARY,fg=$BG,bold] #S #[bg=$BG_DARK,fg=$PRIMARY] "
set -g status-right "#[fg=$MUTED]$THEME_ID #[fg=$SURFACE]#[bg=$SURFACE,fg=$SECONDARY] %H:%M #[fg=$PRIMARY]#[bg=$PRIMARY,fg=$BG,bold] #H "
set -g window-status-format "#[fg=$MUTED] #I:#W "
set -g window-status-current-format "#[bg=$SEL,fg=$FG_BRIGHT,bold] #I:#W "
set -g window-status-separator ""
EOF

    # 6. git / delta theme (activates delta pager only if delta is installed)
    local delta_pager=""
    if command -v delta >/dev/null 2>&1; then
        delta_pager="$(cat <<'DPEOF'
[core]
	pager = delta

[interactive]
	diffFilter = delta --color-only
DPEOF
)"
    fi
    cat > "$OUT_DIR/gitconfig" <<EOF
# Auto-generated by themes/apply-theme.sh
# Theme: $THEME_NAME ($THEME_SUBTITLE)

$delta_pager

[delta]
	navigate = true
	side-by-side = true
	line-numbers = true
	syntax-theme = ansi
	file-style = bold "$PRIMARY"
	file-decoration-style = "$SURFACE" ul
	hunk-header-style = file line-number syntax "$SECONDARY"
	hunk-header-decoration-style = "$SEL" box
	minus-style = syntax "$SURFACE"
	minus-emph-style = "$BG" "$ERR" bold
	plus-style = syntax "$SURFACE"
	plus-emph-style = "$BG" "$OK" bold
	line-numbers-left-style = "$MUTED"
	line-numbers-right-style = "$MUTED"
	line-numbers-zero-style = "$DIM"
	line-numbers-minus-style = "$ERR"
	line-numbers-plus-style = "$OK"
EOF

    # 7. yazi theme
    cat > "$YAZI_THEME_FILE" <<EOF
# Auto-generated by themes/apply-theme.sh
# Theme: $THEME_NAME ($THEME_SUBTITLE)

[manager]
cwd = { fg = "$SECONDARY", bold = true }
hovered = { fg = "$BG", bg = "$PRIMARY", bold = true }
preview_hovered = { underline = true }
find_keyword = { fg = "$TERTIARY", bold = true, italic = true, underline = true }
find_position = { fg = "$SECONDARY", bg = "reset", bold = true }
marker_copied = { fg = "$OK", bg = "$OK" }
marker_cut = { fg = "$ERR", bg = "$ERR" }
marker_marked = { fg = "$PRIMARY", bg = "$PRIMARY" }
marker_selected = { fg = "$TERTIARY", bg = "$TERTIARY" }
tab_active = { fg = "$BG", bg = "$PRIMARY", bold = true }
tab_inactive = { fg = "$MUTED", bg = "$SURFACE" }
border_symbol = "│"
border_style = { fg = "$SURFACE" }

[status]
separator_open = ""
separator_close = ""
mode_normal = { fg = "$BG", bg = "$PRIMARY", bold = true }
mode_select = { fg = "$BG", bg = "$TERTIARY", bold = true }
mode_unset = { fg = "$BG", bg = "$ERR", bold = true }
progress_label = { fg = "$FG_BRIGHT", bold = true }
progress_normal = { fg = "$PRIMARY", bg = "$SURFACE" }
progress_error = { fg = "$ERR", bg = "$SURFACE" }

[input]
border = { fg = "$PRIMARY" }
title = { fg = "$SECONDARY" }
value = { fg = "$FG" }
selected = { reversed = true }

[help]
on = { fg = "$PRIMARY" }
run = { fg = "$SECONDARY" }
desc = { fg = "$FG" }
hovered = { bg = "$SEL", bold = true }
footer = { fg = "$MUTED" }
EOF

    # 8. lazygit theme
    cat > "$OUT_DIR/lazygit.yml" <<EOF
# Auto-generated by themes/apply-theme.sh
# Theme: $THEME_NAME ($THEME_SUBTITLE)

gui:
  nerdFontsVersion: "3"
  showIcons: true
  theme:
    activeBorderColor:
      - "$PRIMARY"
      - bold
    inactiveBorderColor:
      - "$SURFACE"
    optionsTextColor:
      - "$SECONDARY"
    selectedLineBgColor:
      - "$SEL"
    cherryPickedCommitBgColor:
      - "$SEL"
    cherryPickedCommitFgColor:
      - "$SECONDARY"
    unstagedChangesColor:
      - "$WARN"
    defaultFgColor:
      - "$FG"
    searchingActiveBorderColor:
      - "$TERTIARY"
EOF

    # 8b. fastfetch theme (generated from fastfetch/config.jsonc with truecolor hex)
    if [ -f "$FASTFETCH_SRC_FILE" ]; then
        sed -e "s|\"1\": \"cyan\"|\"1\": \"$PRIMARY\"|g" \
            -e "s|\"2\": \"green\"|\"2\": \"$SECONDARY\"|g" \
            -e "s|\"keys\": \"cyan\"|\"keys\": \"$PRIMARY\"|g" \
            -e "s|\"title\": \"green\"|\"title\": \"$SECONDARY\"|g" \
            -e "s|\"user\": \"cyan\"|\"user\": \"$PRIMARY\"|g" \
            -e "s|\"at\": \"white\"|\"at\": \"$MUTED\"|g" \
            -e "s|\"host\": \"green\"|\"host\": \"$SECONDARY\"|g" \
            -e "s|\"keyColor\": \"36\"|\"keyColor\": \"$PRIMARY\"|g" \
            -e "s|\"keyColor\": \"32\"|\"keyColor\": \"$SECONDARY\"|g" \
            "$FASTFETCH_SRC_FILE" > "$FASTFETCH_THEME_FILE"
    fi

    printf "%s\n" "$THEME_ID" > "$OUT_DIR/current"

    # Reload live apps where safe
    if command -v pkill >/dev/null 2>&1; then
        pkill -USR1 -x kitty >/dev/null 2>&1 || true
    fi
    if command -v tmux >/dev/null 2>&1 && tmux list-sessions >/dev/null 2>&1; then
        tmux source-file "$HOME/.config/tmux/tmux.conf" >/dev/null 2>&1 || true
    fi

    apply_kde_wallpapers
    log "Applied theme: $THEME_NAME ($THEME_SUBTITLE)"
    printf "  "; swatch "$BG" "$SURFACE" "$SEL" "$PRIMARY" "$SECONDARY" "$TERTIARY"; printf "\n"
    log "Kitty & tmux reloaded live (running 'theme' inside Fish reloads Fish too; run 'reload' in other open tabs)."
}

if [ "$MODE" = "list" ]; then
    list_themes
    exit 0
fi

if [ -z "$CHOSEN" ]; then
    if [ -t 0 ]; then
        prompt_theme
    else
        CHOSEN="fauna"
    fi
fi

CHOSEN="${CHOSEN,,}"
load_palette "$CHOSEN"
generate_configs
