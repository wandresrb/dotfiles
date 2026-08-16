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
just configs            # aplica todos los symlinks (nvim, ghostty, alacritty, claude)
just nvim-config        # symlink individual
just theme              # muestra el tema activo por herramienta
just theme <slug>       # cambia el tema en alacritty + ghostty + nvim a la vez
just apps / cli / editors   # instala desde los Brewfile correspondientes
just rust / bun / xcode-cli # toolchains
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
`_helpers`, `langs`, `ide`, `cli-tools`, `apps`.

### macOS vs Linux

Las recetas se duplican con los atributos `[macos]` y `[linux]`:

- **macOS** instala con `brew bundle --file brew/<algo>.Brewfile` (Brewfiles separados por
  categoría: `apps`, `cli`, `dev`, `ide`, `terminal`).
- **Linux** pasa por `_pkg`, que detecta dnf/apt/pacman/zypper y **traduce los nombres de
  paquete** (los argumentos se escriben siempre en estilo dnf; `_pkg` los convierte, y un
  nombre traducido a cadena vacía se omite).

Neovim es el caso extremo: en macOS viene del Brewfile, en Linux se compila desde source
(`just/ide.just`, receta `editors`).

### Neovim: dos gestores de plugins a la vez

Esto es lo más delicado del repo. Conviven **vim.pack** (nativo de nvim 0.12) y
**lazy.nvim**, y el orden y la configuración importan:

- `lua/config/pack.lua` → vim.pack. Los archivos de `lua/plugins/pack/*.lua`
  **ejecutan efectos** (hacen su propio `setup()`); no devuelven specs. Los carga un
  escáner propio: primero la lista `ordered` (dependencias reales entre módulos:
  treesitter → textobjects → mini → completion → lsp → snacks → picker) y después el
  resto en orden alfabético.
- `lua/config/lazy.lua` → lazy.nvim. Los archivos de `lua/plugins/lazy/*.lua`
  **devuelven una tabla** (spec). El `import` apunta a `plugins.lazy`, **nunca** a
  `plugins` a secas.
- En `lazy.setup` los `performance` son obligatorios: `reset_packpath = false` y
  `rtp.reset = false`. Con los defaults, lazy reescribe packpath/runtimepath y vim.pack
  revienta con `E919` o pierde sus plugins.

Añadir un plugin de vim.pack = una entrada en `specs` de `config/pack.lua` + un archivo
en `lua/plugins/pack/`. vim.pack no tiene `build =`; los hooks van en el autocmd
`PackChanged` de `config/autocmd.lua`, que es el único. Un `version` semver se
escribe `vim.version.range '1.*'`: como cadena se busca literalmente como rama o
tag, y un `version = '1.*'` aborta el update de **todos** los plugins.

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
tres herramientas, porque ninguna puede leer un archivo común:

- **alacritty** → `alacritty/theme.toml` es un symlink relativo a `alacritty/themes/<slug>.toml`
- **ghostty** → línea `theme = <slug>`, resuelta contra `ghostty/themes/<slug>` (archivos
  **sin extensión**: ghostty busca el nombre exacto)
- **nvim** → `nvim/lua/config/theme.lua` guarda el slug y el mapa slug → nombre real del
  colorscheme (casi nunca coinciden), y `lua/plugins/pack/colorscheme.lua` lo aplica

La receta `just theme <slug>` es la única que debe tocar esas cuatro líneas. Las paletas
de alacritty y ghostty son la misma tabla de 16 colores ANSI escrita en dos formatos: si
tocas una, toca la otra o aparece un salto de tono al entrar y salir de nvim.

### Config de Claude Code

`claude/` se despliega con la receta `just claude`, que enlaza `settings.json`,
`keybindings.json` y, uno a uno, los `agents/`, `skills/` y `commands/`.
