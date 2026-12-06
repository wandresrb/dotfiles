# just/langs.just — toolchains de lenguajes (Rust, Bun, Swift).
# Las instalaciones se lanzan con `just install rust|bun|xcode-cli`.

# Rust: instala rustup y fija stable. Idempotente. (macOS + Linux)
_install-rust:
    #!/usr/bin/env bash
    set -euo pipefail
    # ~/.cargo/bin puede no estar en el PATH todavía (shell sin rc.sh).
    export PATH="$HOME/.cargo/bin:$PATH"
    if command -v rustup >/dev/null 2>&1; then
        echo "rustup ya instalado: $(rustup --version | head -n1)"
    else
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
            | sh -s -- -y --default-toolchain stable
    fi
    source "$HOME/.cargo/env"
    rustup default stable
    rustc --version && cargo --version

# Nota: para desarrollo iOS necesitas ademas Xcode completo (App Store).
# macOS: Command Line Tools de Xcode (clang, git, swift de CLI).
[macos]
_install-xcode-cli:
    #!/usr/bin/env bash
    set -euo pipefail
    if xcode-select -p >/dev/null 2>&1; then
        echo "Xcode CLT ya instaladas: $(xcode-select -p)"
    else
        xcode-select --install
        echo "Acepta el dialogo para instalar las Command Line Tools."
    fi

# Bun: instalador oficial (queda en ~/.bun/bin). Idempotente. (macOS + Linux)
# Sin el guard, reinstalar reescribe ~/.bashrc / ~/.zshrc en cada pasada.
_install-bun:
    #!/usr/bin/env bash
    set -euo pipefail
    BUN="$HOME/.bun/bin/bun"
    if [ -x "$BUN" ]; then
        echo "bun ya instalado: $("$BUN" --version)"
    else
        curl -fsSL https://bun.sh/install | bash
    fi

# --- Swift (swiftly) ---------------------------------------------------
# swiftly no se instala desde aquí: estas recetas asumen que ya está en
# ~/.local/share/swiftly (o $SWIFTLY_HOME_DIR).

# Imprime el snippet para activar Swift (swiftly) en tu shell.
[group('langs')]
env:
    @echo 'source "{{swiftly_home}}/env.sh"'

# macOS: anade el source de swiftly a ~/.zshrc si falta.
[macos]
[group('langs')]
setup-shell:
    #!/usr/bin/env bash
    set -euo pipefail
    LINE='source "{{swiftly_home}}/env.sh"'
    if grep -qF "$LINE" "$HOME/.zshrc" 2>/dev/null; then
        echo "~/.zshrc ya tiene el source de swiftly."
    else
        echo "$LINE" >> "$HOME/.zshrc"
        echo "Anadido a ~/.zshrc. Abre una shell nueva."
    fi

# Linux: anade el source de swiftly a ~/.bashrc si falta.
[linux]
[group('langs')]
setup-shell:
    #!/usr/bin/env bash
    set -euo pipefail
    LINE='source "{{swiftly_home}}/env.sh"'
    if grep -qF "$LINE" "$HOME/.bashrc" 2>/dev/null; then
        echo "~/.bashrc ya tiene el source de swiftly."
    else
        echo "$LINE" >> "$HOME/.bashrc"
        echo "Anadido a ~/.bashrc. Abre una shell nueva."
    fi

# Version y ubicacion del toolchain de Swift activo.
[group('langs')]
info:
    #!/usr/bin/env bash
    set -euo pipefail
    source "{{swiftly_home}}/env.sh"
    swift --version
    echo "swift: $(which swift)"
    swiftly list
