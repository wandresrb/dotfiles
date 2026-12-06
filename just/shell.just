# just/shell.just — config de la shell (bash en Linux, zsh en macOS).
# Los archivos viven en shell/ y solo se tocan desde estas recetas.

# dotfiles/shell -> ~/.config/shell, y un enganche mínimo en la shell del
# sistema. No se toca ~/.bashrc ni se reemplaza ~/.zshrc: los instaladores
# (bun, rustup, swiftly…) escriben ahí y un symlink los haría pelear con el repo.

# Linux: el ~/.bashrc de Fedora ya sourcea ~/.bashrc.d/*, basta con un enlace.
[linux]
[group('shell')]
[doc('Enlaza shell/ y la engancha en bash (alias, zoxide, fzf, PATH).')]
shell-config:
    #!/usr/bin/env bash
    set -euo pipefail
    just _link "{{dots}}/shell" "{{shell_dir}}"
    just _link "{{shell_dir}}/rc.sh" "{{home}}/.bashrc.d/dotfiles.sh"
    if ! grep -q 'bashrc.d' "{{home}}/.bashrc" 2>/dev/null; then
        # Debian/Arch no traen el bucle de ~/.bashrc.d: se añade la línea directa.
        echo '[ -f ~/.config/shell/rc.sh ] && . ~/.config/shell/rc.sh' >> "{{home}}/.bashrc"
        echo "  +  ~/.bashrc (source de rc.sh)"
    fi
    echo "Abre una shell nueva (o: exec bash)."

# macOS: zsh no tiene ~/.zshrc.d; se añade una línea source si falta.
[macos]
[group('shell')]
[doc('Enlaza shell/ y la engancha en zsh (alias, zoxide, fzf, PATH).')]
shell-config:
    #!/usr/bin/env bash
    set -euo pipefail
    just _link "{{dots}}/shell" "{{shell_dir}}"
    LINE='[ -f ~/.config/shell/rc.sh ] && . ~/.config/shell/rc.sh'
    grep -qF "$LINE" "{{home}}/.zshrc" 2>/dev/null || echo "$LINE" >> "{{home}}/.zshrc"
    echo "Abre una shell nueva (o: exec zsh)."

# Comprueba la sintaxis de shell/ en bash y, si está, en zsh.
[group('shell')]
shell-check:
    #!/usr/bin/env bash
    set -euo pipefail
    bash -n "{{dots}}"/shell/*.sh && echo "  ok  bash"
    if command -v zsh >/dev/null 2>&1; then
        zsh -n "{{dots}}"/shell/*.sh && echo "  ok  zsh"
    else
        echo "  --  zsh no instalado"
    fi
