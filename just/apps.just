# just/apps.just — apps de sistema / utilidades GUI. Se lanza con `just install apps`.

# macOS: instala las apps (casks) desde brew/apps.Brewfile.
[macos]
_install-apps: _brew
    brew bundle --file "{{dots}}/brew/apps.Brewfile"

# (Linux: pendiente — flatpak/rpm segun distro. Por eso `apps` solo es una
# parte válida de `install` en macOS.)
