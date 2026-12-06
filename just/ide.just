# just/ide.just — editores y sus configuraciones (symlinks a ~/.config).

# --- Instalacion (se lanza con `just install editors|terminal`) --------

# Linux: compila Neovim desde source (tag stable).
[linux]
_install-editors:
    #!/usr/bin/env bash
    set -euo pipefail
    just _pkg ninja-build cmake gcc gcc-c++ make unzip gettext curl glibc-gconv-extra
    SRC="{{neovim_src}}"
    if [ -d "$SRC/.git" ]; then
        # `stable` es un tag que neovim mueve en cada release: sin --force,
        # fetch lo rechaza ("would clobber existing tag") y set -e corta aquí.
        git -C "$SRC" fetch --tags --force origin
    else
        mkdir -p "$(dirname "$SRC")"
        git clone https://github.com/neovim/neovim "$SRC"
    fi
    # Es un tag, no una rama: no hay nada que hacer pull, basta con moverse a él.
    git -C "$SRC" checkout --detach stable
    make -C "$SRC" CMAKE_BUILD_TYPE=RelWithDebInfo -j"$(nproc)"
    sudo make -C "$SRC" install
    hash -r
    nvim --version | head -n1

# macOS: instala editores (neovim, vscode, claude-code) del Brewfile.
[macos]
_install-editors: _brew
    brew bundle --file "{{dots}}/brew/ide.Brewfile"

# macOS: instala terminales y multiplexor (ghostty, alacritty, tmux) del Brewfile.
[macos]
_install-terminal: _brew
    brew bundle --file "{{dots}}/brew/terminal.Brewfile"

# Linux: terminales y multiplexor. ghostty sale de un copr (solo dnf).
# zellij ya no se instala; su config (zellij-config) sigue por si está presente.
[linux]
_install-terminal:
    #!/usr/bin/env bash
    set -euo pipefail
    just _pkg tmux alacritty
    if command -v dnf >/dev/null 2>&1 && ! command -v ghostty >/dev/null 2>&1; then
        sudo dnf -y copr enable scottames/ghostty
        sudo dnf -y install ghostty
    fi

# --- Configuraciones (symlinks, iguales en macOS y Linux) --------------

# Symlink de la config de Neovim: dotfiles/nvim -> ~/.config/nvim.
[group('ide')]
nvim-config:
    @just _link "{{dots}}/nvim" "{{nvim_dir}}"

# Symlink de la config de Ghostty: dotfiles/ghostty -> ~/.config/ghostty.
[group('ide')]
ghostty-config:
    @just _link "{{dots}}/ghostty" "{{ghostty_dir}}"

# Symlink de la config de Alacritty: dotfiles/alacritty -> ~/.config/alacritty.
[group('ide')]
alacritty-config:
    @just _link "{{dots}}/alacritty" "{{alacritty_dir}}"

# Symlink de la config de Zellij: dotfiles/zellij -> ~/.config/zellij.
[group('ide')]
zellij-config:
    @just _link "{{dots}}/zellij" "{{zellij_dir}}"

# Symlink de la config de Tmux: dotfiles/tmux -> ~/.config/tmux.
[group('ide')]
tmux-config:
    @just _link "{{dots}}/tmux" "{{tmux_dir}}"

# Se enlaza el directorio entero para que termo-pack-lock.json caiga en el repo.
# En pausa (el termo actual no tiene Lua, `configs` no la aplica): dotfiles/termo -> ~/.config/termo.
[group('ide')]
termo-config:
    @just _link "{{dots}}/termo" "{{termo_dir}}"

# Reconcilia la config de Claude (settings, keybindings, agents, skills, commands).
[group('ide')]
claude:
    #!/usr/bin/env bash
    set -euo pipefail
    DOTS="{{dots}}/claude"; CLAUDE="{{claude_dir}}"
    just _link "$DOTS/settings.json"    "$CLAUDE/settings.json"
    just _link "$DOTS/keybindings.json" "$CLAUDE/keybindings.json"
    mkdir -p "$CLAUDE/agents" "$CLAUDE/skills" "$CLAUDE/commands"
    for f in "$DOTS"/agents/*.md;  do just _link "$f" "$CLAUDE/agents/$(basename "$f")";  done
    for d in "$DOTS"/skills/*/;    do just _link "$d" "$CLAUDE/skills/$(basename "$d")";   done
    for f in "$DOTS"/commands/*.md; do just _link "$f" "$CLAUDE/commands/$(basename "$f")"; done
    echo "Listo."

# --- Tema compartido ---------------------------------------------------

# Cambia el tema de alacritty+ghostty+tmux+zellij+nvim+termo a la vez (sin arg: muestra el activo).
[group('ide')]
theme slug="":
    #!/usr/bin/env bash
    set -euo pipefail
    DOTS="{{dots}}"
    VALID="kanagawa catppuccin nord gruvbox rose-pine"
    slug="{{slug}}"

    if [ -z "$slug" ]; then
        echo "Tema activo por herramienta:"
        printf '  %-10s %s\n' alacritty "$(basename "$(readlink "$DOTS/alacritty/theme.toml")" .toml)"
        printf '  %-10s %s\n' ghostty   "$(sed -n 's/^theme = //p' "$DOTS/ghostty/config" | head -1)"
        printf '  %-10s %s\n' tmux      "$(basename "$(readlink "$DOTS/tmux/theme.conf")" .conf)"
        printf '  %-10s %s\n' zellij    "$(sed -n 's/^theme "\(.*\)"/\1/p' "$DOTS/zellij/config.kdl" | head -1)"
        printf '  %-10s %s\n' nvim      "$(sed -n "s/^local slug = '\(.*\)'/\1/p" "$DOTS/nvim/lua/config/theme.lua" | head -1)"
        printf '  %-10s %s\n' termo     "$(sed -n 's/^return "\(.*\)"/\1/p' "$DOTS/termo/lua/config/slug.lua" | head -1)"
        echo
        echo "Disponibles: $VALID"
        exit 0
    fi

    case " $VALID " in
        *" $slug "*) ;;
        *) echo "Tema desconocido: $slug" >&2; echo "Validos: $VALID" >&2; exit 1 ;;
    esac

    # sed -i con sufijo es lo único que aceptan igual GNU (Linux) y BSD (macOS):
    # `sed -i ''` es solo de macOS y en Linux toma '' como el script.
    subst() { sed -i.bak "$1" "$2" && rm -f "$2.bak"; }

    ln -sfn "themes/$slug.toml" "$DOTS/alacritty/theme.toml"
    subst "s/^theme = .*/theme = $slug/"            "$DOTS/ghostty/config"
    ln -sfn "themes/$slug.conf" "$DOTS/tmux/theme.conf"
    subst "s/^theme \".*\"/theme \"$slug\"/"          "$DOTS/zellij/config.kdl"
    subst "s/^local slug = '.*'/local slug = '$slug'/" "$DOTS/nvim/lua/config/theme.lua"
    printf 'return "%s"\n' "$slug" > "$DOTS/termo/lua/config/slug.lua"

    if command -v tmux >/dev/null 2>&1; then
        tmux source-file "$DOTS/tmux/theme.conf" 2>/dev/null || true
    fi
    # termo es tmux sin Lua por ahora: no tiene run-lua, el tema entra por theme.conf.
    # slug.lua se sigue escribiendo arriba para que la config Lua esté al día cuando vuelva.

    echo "Tema: $slug"
    echo "  alacritty  recarga sola al guardar"
    echo "  ghostty    recarga con Cmd+Shift+,"
    echo "  tmux       recargado en caliente si hay una sesión activa"
    echo "  zellij     solo en sesiones nuevas (no recarga en caliente)"
    echo "  nvim       al reiniciar el editor"
    echo "  termo      comparte theme.conf con tmux (Lua en pausa)"

# Aplica todas las configuraciones de editores de una vez.
[group('ide')]
configs: nvim-config ghostty-config alacritty-config tmux-config zellij-config shell-config claude
