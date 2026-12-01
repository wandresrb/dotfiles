# shell/aliases.sh — alias y funciones (bash y zsh). Lo carga shell/rc.sh.

_has() { command -v "$1" >/dev/null 2>&1; }

# Debian/Ubuntu instalan bat y fd con otro nombre por choques con paquetes viejos.
_has batcat && ! _has bat && alias bat=batcat
_has fdfind && ! _has fd  && alias fd=fdfind

# --- Navegación ---------------------------------------------------------
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias -- -='cd -'
alias dev='cd ~/developer'
alias dots='cd ~/developer/dotfiles'

# --- Listado ------------------------------------------------------------
if _has eza; then
    alias ls='eza --group-directories-first'
    alias ll='eza -l --git --group-directories-first --time-style=relative'
    alias la='eza -la --git --group-directories-first --time-style=relative'
    alias lt='eza --tree --level=2 --git-ignore'
else
    alias ll='ls -lh'
    alias la='ls -lah'
fi

# --- Lectura / búsqueda -------------------------------------------------
# Solo en interactivo: `cat` con paginador y números rompería pipes en scripts,
# pero los alias no llegan a los scripts, así que aquí es seguro.
_has bat && alias cat='bat --paging=never --style=plain'
alias grep='grep --color=auto'

# --- Editor -------------------------------------------------------------
alias v='nvim'
alias vi='nvim'
alias vim='nvim'

# --- Git ----------------------------------------------------------------
alias g='git'
alias gs='git status -sb'
alias ga='git add'
alias gaa='git add -A'
alias gc='git commit'
alias gcm='git commit -m'
alias gca='git commit --amend --no-edit'
alias gco='git checkout'
alias gsw='git switch'
alias gb='git branch'
alias gd='git diff'
alias gds='git diff --staged'
alias gl='git log --oneline --graph --decorate -20'
alias gp='git push'
alias gpf='git push --force-with-lease'
alias gpl='git pull --rebase'
_has lazygit && alias lg='lazygit'

# --- Multiplexores ------------------------------------------------------
alias t='tmux new -A -s main'      # entra a la sesión "main" o la crea
alias ta='tmux attach'
alias tl='tmux ls'

# --- Varios -------------------------------------------------------------
alias j='just'
alias c='clear'
alias reload='exec "$SHELL" -l'
alias path='echo "$PATH" | tr ":" "\n"'
alias mkdir='mkdir -p'
alias df='df -h'
alias du='du -h'
alias free='free -h'

# Crea un directorio y entra en él.
mkcd() { mkdir -p "$1" && cd "$1"; }

# Abre en nvim un archivo elegido con fzf (con preview de bat).
vf() {
    local f
    f=$(fzf --preview 'bat --color=always --style=numbers {} 2>/dev/null || cat {}') && nvim "$f"
}

unset -f _has
