# ╔═════════════════════════════════════════════════════════════════╗
# ║                   FISH SHELL CONFIGURATION                      ║
# ║             Theme: Deep Pine & Luminous Teal (Rice)             ║
# ╚═════════════════════════════════════════════════════════════════╝
# Reload live anytime with: reload  (or `source ~/.config/fish/config.fish`)

# -------------------------------------------------------------------
# 1. ENVIRONMENT & PATH
# -------------------------------------------------------------------
# Portable user bin paths (works regardless of username or distro)
fish_add_path -g ~/.local/bin ~/bin

# Default terminal text editor
# Toggle: change `nano` to `nvim`, `vim`, or `micro` if preferred.
set -gx EDITOR nano
set -gx VISUAL nano

# -------------------------------------------------------------------
# 2. FZF THEME (DEEP PINE & TEAL)
# -------------------------------------------------------------------
if type -q fzf
    set -gx FZF_DEFAULT_OPTS "--color=bg+:#1e3f3b,bg:#0b1414,spinner:#2dd4bf,hl:#34d399 \
--color=fg:#d5ece6,header:#5eead4,info:#6ee7b7,pointer:#2dd4bf \
--color=marker:#2dd4bf,fg+:#f0fdf9,prompt:#2dd4bf,hl+:#5eead4 \
--border=rounded --prompt='󰍉 ' --pointer='❯' --marker='✔ '"
end

# -------------------------------------------------------------------
# 3. INTERACTIVE SESSION CONFIG
# -------------------------------------------------------------------
if status is-interactive

    # --- Key Bindings ----------------------------------------------
    # Default is Emacs-style bindings (Ctrl+A/E/K/R).
    # Toggle: uncomment below for Vi mode in Fish.
    # fish_vi_key_bindings

    # --- Pine & Teal Syntax Highlighting Colors --------------------
    set -g fish_color_normal d5ece6
    set -g fish_color_command 2dd4bf --bold
    set -g fish_color_keyword 5eead4
    set -g fish_color_quote 6ee7b7
    set -g fish_color_redirection 38bdf8
    set -g fish_color_end a7f3d0
    set -g fish_color_error f87171
    set -g fish_color_param 99f6e4
    set -g fish_color_comment 4e7a70
    set -g fish_color_selection --background=1e3f3b
    set -g fish_color_search_match --background=1e3f3b
    set -g fish_color_operator 2dd4bf
    set -g fish_color_escape 5eead4
    set -g fish_color_autosuggestion 42615a
    set -g fish_color_cancel f87171
    set -g fish_color_cwd 2dd4bf
    set -g fish_color_user 34d399
    set -g fish_color_host 5eead4

    # --- Autocompletion Pager Colors -------------------------------
    set -g fish_pager_color_progress 2dd4bf --background=132221
    set -g fish_pager_color_prefix 2dd4bf --bold --underline
    set -g fish_pager_color_completion d5ece6
    set -g fish_pager_color_description 6ee7b7
    set -g fish_pager_color_selected_background --background=1e3f3b

    # --- Modern CLI Replacements -----------------------------------
    # Note: Debian/Ubuntu package `bat` as `batcat` — handle both cleanly.
    if type -q eza
        alias ls='eza --icons=auto --group-directories-first'
        alias ll='eza -lh --icons=auto --group-directories-first --git'
        alias la='eza -lah --icons=auto --group-directories-first --git'
        alias lt='eza --tree --level=2 --icons=auto'
    end

    if type -q bat
        alias cat='bat --style=plain --paging=never'
    else if type -q batcat
        alias bat='batcat'
        alias cat='batcat --style=plain --paging=never'
    end

    # --- Quality of Life Aliases -----------------------------------
    alias cls='clear'
    alias c='clear'
    alias ..='cd ..'
    alias ...='cd ../..'
    alias ....='cd ../../..'
    alias g='git'
    alias reload='source ~/.config/fish/config.fish'

    # Optional aliases (uncomment to enable)
    # alias gs='git status -sb'
    # alias gl='git log --oneline --graph --decorate -n 15'
    # alias df='df -h'
    # alias free='free -h'

    # --- Tool Integrations -----------------------------------------
    # FZF fuzzy finder (Ctrl+R history, Ctrl+T files, Alt+C dirs)
    # Toggle: comment out to disable any integration.
    if type -q fzf
        fzf --fish 2>/dev/null | source
    end

    # Zoxide smart cd (`z <dir>`)
    if type -q zoxide
        zoxide init fish | source
    end

    # Starship prompt (reads ~/.config/starship.toml)
    if type -q starship
        starship init fish | source
    end

    # --- Startup Greeting ------------------------------------------
    # Toggle: leave body empty (`function fish_greeting; end`) to start cleanly without fastfetch.
    function fish_greeting
        if type -q fastfetch
            fastfetch
        end
    end
end
