# shell/rc.sh — punto de entrada común para bash (Linux) y zsh (macOS).
# Se despliega con `just shell-config`:
#   Linux → ~/.bashrc.d/dotfiles.sh (el ~/.bashrc de Fedora ya sourcea ~/.bashrc.d/*)
#   macOS → una línea `source` en ~/.zshrc
# Todo va protegido con `command -v`: en una máquina recién instalada, sin las
# herramientas todavía, la shell tiene que arrancar igual y sin errores.

# Solo shells interactivas: scp/rsync abren una shell no interactiva y cualquier
# salida por stdout les rompe el protocolo.
case $- in *i*) ;; *) return ;; esac

if [ -n "${ZSH_VERSION:-}" ]; then _sh=zsh; else _sh=bash; fi
_shdir="$HOME/.config/shell"

# --- PATH ---------------------------------------------------------------
# Se añade solo si falta: al abrir una shell dentro de tmux/zellij el PATH
# heredado ya los trae y se duplicarían en cada nivel.
_path_add() { case ":$PATH:" in *":$1:"*) ;; *) [ -d "$1" ] && PATH="$1:$PATH" ;; esac; }
_path_add "$HOME/.local/bin"
_path_add "$HOME/.cargo/bin"
_path_add "$HOME/go/bin"        # lazygit vía `go install` (receta lazygit)
_path_add "$HOME/.bun/bin"
export PATH
unset -f _path_add

# --- Entorno ------------------------------------------------------------
export EDITOR=nvim VISUAL=nvim
export MANPAGER="nvim +Man!"
# -R deja pasar los colores de delta/bat; -F sale solo si cabe en pantalla.
export LESS="-R -F -i"

# --- Historial ----------------------------------------------------------
if [ "$_sh" = bash ]; then
    HISTSIZE=50000 HISTFILESIZE=100000
    HISTCONTROL=ignoreboth:erasedups
    # Sin histappend, la última shell en cerrarse pisa el historial de las demás
    # (con varios panes de tmux abiertos se pierde casi todo).
    shopt -s histappend checkwinsize globstar 2>/dev/null
else
    HISTFILE="${HISTFILE:-$HOME/.zsh_history}" HISTSIZE=50000 SAVEHIST=50000
    setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE
fi

# --- Integraciones ------------------------------------------------------
# fzf ≥ 0.48 trae su propia integración (Ctrl-R, Ctrl-T, Alt-C); los scripts
# sueltos de /usr/share cambian de ruta entre distros.
if command -v fzf >/dev/null 2>&1; then
    if command -v fd >/dev/null 2>&1; then
        export FZF_DEFAULT_COMMAND="fd --type f --hidden --exclude .git"
        export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
        export FZF_ALT_C_COMMAND="fd --type d --hidden --exclude .git"
    fi
    eval "$(fzf --$_sh 2>/dev/null)"
fi

# zoxide va al final de las integraciones: engancha PROMPT_COMMAND/chpwd y si
# algo lo reescribe después deja de registrar directorios sin avisar.
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init "$_sh")"

[ -f "$_shdir/aliases.sh" ] && . "$_shdir/aliases.sh"
# Para lo que no debe ir al repo (tokens, rutas de una sola máquina).
[ -f "$_shdir/local.sh" ] && . "$_shdir/local.sh"

unset _sh _shdir
