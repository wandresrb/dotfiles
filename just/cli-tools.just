# just/cli-tools.just — utilidades de terminal. Se lanza con `just install cli`.

# Linux: instala el set de herramientas CLI con el gestor del sistema.
# Es la misma lista que brew/cli.Brewfile: si añades algo aquí, añádelo allí.
# lazygit ya está en los repos de Fedora (antes había que compilarlo con Go).
[linux]
_install-cli:
    @just _pkg git ripgrep fd-find fzf bat eza zoxide gh glab git-delta lazygit just tree-sitter-cli

# macOS: instala el set de herramientas CLI desde brew/cli.Brewfile.
[macos]
_install-cli: _brew
    brew bundle --file "{{dots}}/brew/cli.Brewfile"
