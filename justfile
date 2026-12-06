# justfile — dotfiles: entorno de desarrollo (macOS + Linux).
# `just` (sin args) lista las recetas agrupadas por categoria.
# Config por symlinks + toolchains + apps. Requiere: just, curl.
#
# Arranque en una máquina nueva:
#   just install           # todo lo base + symlinks de config
#   just install cli rust  # solo esas partes
#   just install apps      # (macOS) apps GUI, no entran en `just install`

set shell := ["bash", "-uc"]

# --- Modulos por categoria ---------------------------------------------
import 'just/_helpers.just'
import 'just/langs.just'
import 'just/ide.just'
import 'just/cli-tools.just'
import 'just/shell.just'
import 'just/apps.just'

# --- Rutas compartidas -------------------------------------------------
dots         := justfile_directory()
home         := env("HOME")
claude_dir   := home / ".claude"
nvim_dir     := home / ".config" / "nvim"
ghostty_dir  := home / ".config" / "ghostty"
alacritty_dir := home / ".config" / "alacritty"
zellij_dir   := home / ".config" / "zellij"
tmux_dir     := home / ".config" / "tmux"
termo_dir    := home / ".config" / "termo"
shell_dir    := home / ".config" / "shell"
neovim_src   := env("NEOVIM_SRC_DIR", home / ".local" / "src" / "neovim")
swiftly_home := env("SWIFTLY_HOME_DIR", home / ".local" / "share" / "swiftly")
swiftly_bin  := swiftly_home / "bin"

# Receta por defecto: lista agrupada de recetas.
default:
    @just --list

# Punto de entrada único para instalar. Las recetas reales son privadas
# (_install-<parte>) para que `just --list` no mezcle "instalar" con "configurar".
# Se validan todas las partes antes de empezar: una errata al final de la lista
# no debe dejar la máquina instalada a medias.
install_base  := "cli rust bun terminal editors"
install_extra := if os() == "macos" { "apps xcode-cli" } else { "" }

[group('setup')]
[doc('Instala por partes (cli rust bun terminal editors…); sin args: todo + configs.')]
install *parts:
    #!/usr/bin/env bash
    set -euo pipefail
    VALID="{{install_base}} {{install_extra}}"
    parts="{{parts}}"
    all=false
    if [ -z "$parts" ]; then parts="{{install_base}}"; all=true; fi
    for p in $parts; do
        case " $VALID " in
            *" $p "*) ;;
            *) echo "Parte desconocida: $p" >&2; echo "Válidas: $VALID" >&2; exit 1 ;;
        esac
    done
    for p in $parts; do just "_install-$p"; done
    if $all; then just configs; echo "Listo. Abre una shell nueva."; fi

# --- Estado ------------------------------------------------------------

# Estado de los symlinks de config (nvim, ghostty, alacritty, zellij, tmux, termo, shell, claude).
[group('status')]
status:
    #!/usr/bin/env bash
    for t in "{{nvim_dir}}" "{{ghostty_dir}}" "{{alacritty_dir}}" "{{zellij_dir}}" "{{tmux_dir}}" "{{termo_dir}}" "{{shell_dir}}" "{{claude_dir}}/settings.json"; do
        echo "=== $t ==="
        ls -la "$t" 2>/dev/null || echo "  no existe"
    done
