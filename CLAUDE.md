# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Personal dotfiles for macOS **and** Linux. There is no build and no test suite — the
"product" is a set of config directories deployed into `~/.config` as symlinks, plus
`just` recipes that install the toolchains around them.

Comments and recipe docs are written in **Spanish**, and they explain *why* a setting
exists (usually a bug it prevents), not what it does. Match that when editing.

## Commands

`just` is the entry point for everything.

```bash
just                    # lista agrupada de todas las recetas
just status             # estado de los symlinks de config
just configs            # aplica todos los symlinks (nvim, ghostty, alacritty, tmux, zellij, shell, claude)
just shell-config       # alias, zoxide, fzf, PATH (shell/ → ~/.config/shell; bash y zsh)
just nvim-config        # symlink individual
just tmux-config        # symlink de tmux (~/.config/tmux)
just theme              # muestra el tema activo por herramienta
just theme <slug>       # cambia el tema en alacritty + ghostty + tmux + zellij + nvim a la vez
just install            # máquina nueva: cli rust bun terminal editors + configs
just install cli rust   # solo esas partes (apps y xcode-cli: solo macOS, fuera del "todo")
```

Lua se formatea con **stylua** (config en `nvim/.stylua.toml`), que instala mason y
dispara conform al guardar. Para formatear a mano desde nvim: `<leader>f`.

Para verificar un cambio de nvim sin abrir la UI, `--headless` con un `defer_fn` es lo
que funciona (los plugins se cargan de forma asíncrona, así que comprobar en el acto da
resultados falsos):

```bash
nvim --headless "+lua vim.defer_fn(function() print(vim.g.colors_name) vim.cmd('qa!') end, 3000)"
```

## Arquitectura

### Despliegue por symlinks (`just/_helpers.just`)

Todo pasa por la receta interna `_link src dst`. **Es destructiva de forma silenciosa**:
si `dst` ya existe lo mueve a `dst.bak` antes de crear el enlace. Antes de ejecutar
cualquier receta `*-config` conviene mirar qué hay en el destino.

El `justfile` raíz solo define rutas compartidas e importa los módulos de `just/`:
`_helpers`, `langs`, `ide`, `cli-tools`, `shell`, `apps`.

### Instalación: `just install <parte>`

`install` es el único punto de entrada para instalar. Valida las partes y llama a
`just _install-<parte>`; las recetas reales son privadas para que `just --list` no las
mezcle con las de config. Añadir una parte = una receta `_install-<x>` (por SO si hace
falta) y el nombre en `install_base` o `install_extra` del `justfile`.

### macOS vs Linux

Las recetas se duplican con los atributos `[macos]` y `[linux]`:

- **macOS** instala con `brew bundle --file brew/<algo>.Brewfile` (Brewfiles separados por
  categoría: `apps`, `cli`, `dev`, `ide`, `terminal`).
- **Linux** pasa por `_pkg`, que detecta dnf/apt/pacman/zypper y **traduce los nombres de
  paquete** (los argumentos se escriben siempre en estilo dnf; `_pkg` los convierte, y un
  nombre traducido a cadena vacía se omite).

Neovim es el caso extremo: en macOS viene del Brewfile, en Linux se compila desde source
(`just/ide.just`, receta `editors`).

### Neovim: plugins con vim.pack

Un solo gestor: **vim.pack** (nativo de nvim 0.12). lazy.nvim se retiró; ya no hay
`reset_packpath`/`rtp.reset` que vigilar.

- `lua/config/pack.lua` → vim.pack. Los archivos de `lua/plugins/pack/*.lua`
  **ejecutan efectos** (hacen su propio `setup()`); no devuelven specs. Los carga un
  escáner propio: primero la lista `ordered` (dependencias reales entre módulos:
  treesitter → textobjects → mini → completion → lsp → snacks → picker) y después el
  resto en orden alfabético.
- vim.pack no tiene `ft =`/`cmd =`/`keys =`. Para cargar en diferido (ver
  `plugins/pack/dap.lua`): `vim.pack.add(specs, { load = function() end })` instala sin
  cargar, y se hace `vim.cmd.packadd` a mano. Con `load = false` NO basta: es
  `packadd!` y nvim sourcea `plugin/` igualmente al terminar el arranque.

Añadir un plugin = un archivo en `lua/plugins/pack/` que haga su `vim.pack.add` (o, si lo
usa más de un módulo, una entrada en `specs` de `config/pack.lua`). vim.pack no tiene `build =`; los hooks van en el autocmd
`PackChanged` de `config/autocmd.lua`, que es el único. Un `version` semver se
escribe `vim.version.range '1.*'`: como cadena se busca literalmente como rama o
tag, y un `version = '1.*'` aborta el update de **todos** los plugins.

### Neovim: completado con dos motores

`plugins/pack/completion.lua` reparte por filetype: **nativo** (`autocomplete` +
`vim.lsp.completion`) para json, jsonc, yaml, toml, markdown, mdx, just, meson y
gitcommit; **blink.cmp** para el resto. Mover un lenguaje de bando = tocar la lista
`native` de ese archivo. blink se apaga en los filetypes nativos con su `enabled`
(si no, salen dos menús) y su `setup()` espera al primer `InsertEnter`/`CmdlineEnter`.
No hay LuaSnip: blink expande con `vim.snippet` y lee friendly-snippets él mismo.

### Neovim: LSP (enfoque nativo 0.12)

- Las configs **por servidor** viven en `after/lsp/<nombre>.lua` y devuelven una tabla.
  Van en `after/` a propósito: nvim-lspconfig trae las suyas al mismo nivel de precedencia
  y ganaría la suya.
- `lua/plugins/pack/lsp.lua` decide qué se instala y qué se habilita (`vim.lsp.enable`).
- `mason-lspconfig` va con `automatic_enable = false` deliberadamente: en `true` habilita
  cualquier servidor presente en mason y arranca un `rust_analyzer` que choca con el de
  rustaceanvim.
- **rustaceanvim gestiona su propio rust-analyzer**: no lleva `.setup()`, no pasa por
  lspconfig y por eso `rust_analyzer` no está en la lista `servers`. Se configura con
  `vim.g.rustaceanvim`.

### Tema compartido

Un mismo slug (`kanagawa`, `catppuccin`, `nord`, `gruvbox`, `rose-pine`) se replica en
cinco herramientas, porque ninguna puede leer un archivo común:

- **alacritty** → `alacritty/theme.toml` es un symlink relativo a `alacritty/themes/<slug>.toml`
- **ghostty** → línea `theme = <slug>`, resuelta contra `ghostty/themes/<slug>` (archivos
  **sin extensión**: ghostty busca el nombre exacto)
- **tmux** → `tmux/theme.conf` es un symlink relativo a `tmux/themes/<slug>.conf`
- **zellij** → línea `theme "<slug>"` en `zellij/config.kdl`, resuelta contra
  `zellij/themes/<slug>.kdl`. Los cinco están escritos a mano aunque zellij traiga
  `kanagawa` y `catppuccin-mocha` de fábrica: los suyos no son nuestra tabla ANSI, y de
  `nord`, `rose-pine` y gruvbox **oscuro** no trae ninguno (solo `gruvbox-light`)
- **nvim** → `nvim/lua/config/theme.lua` guarda el slug y el mapa slug → nombre real del
  colorscheme (casi nunca coinciden), y `lua/plugins/pack/colorscheme.lua` lo aplica

La receta `just theme <slug>` es la única que debe tocar esas líneas. Las paletas de
alacritty, ghostty, tmux y zellij son la misma tabla de 16 colores ANSI escrita en cuatro formatos:
si tocas una, toca las otras o aparece un salto de tono al entrar y salir de nvim.

### Tmux

- Prefijo: **`Ctrl-a`** (removido `Ctrl-b`).
- Navegación fluida: `christoomey/vim-tmux-navigator` permite cambiar de panel en tmux y splits en nvim con `Ctrl-h/j/k/l`.
- Splits: `|` (vertical) y `-` (horizontal) abren en la ruta actual `pane_current_path`.
- Plugins con TPM (auto-instalado en `~/.config/tmux/plugins/tpm`): `tmux-sensible`, `vim-tmux-navigator`, `tmux-yank`, `tmux-resurrect`, `tmux-continuum`.

### Zellij

`default_mode` es **`locked`**, no `normal`, y eso no es cosmético: en normal zellij se
queda con `Ctrl-n/o/p/t/s/h/b/q` antes de que lleguen a nvim, donde son el jumplist, el
autocompletado y las macros.

Toda la capa Alt de zellij vive en `shared_except "locked"`, así que en locked **no queda
nada** salvo `Ctrl-g`. Por eso `config.kdl` la repone entera en su bloque `locked {}`: sin
ella no hay forma de volver a nvim desde un pane que no sea nvim.

`copy_command` y `copy_clipboard` no se combinan: con `copy_command` puesto, zellij ignora
`copy_clipboard` por completo.

Para validar un cambio sin abrir la UI (incluidos los `themes/` y los `bind`):

```bash
zellij setup --check      # "[CONFIG FILE]: Well defined." o el error con archivo:línea
```

### Config de Claude Code

`claude/` se despliega con la receta `just claude`, que enlaza `settings.json`,
`keybindings.json` y, uno a uno, los `agents/`, `skills/` y `commands/`.
