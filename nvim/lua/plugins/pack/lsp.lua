-- LSP: qué instalar y qué habilitar.
--
-- Las configs POR SERVIDOR no están aquí: son archivos que devuelven una tabla
-- en `after/lsp/<nombre>.lua` (ver `:h lsp-config`). Van en `after/` y no en
-- `lsp/` porque nvim-lspconfig trae los suyos en el mismo nivel de precedencia
-- y ganaba el suyo; `after/` gana siempre (`:h lsp-config-merge`, punto 3).

local servers = {
  'lua_ls',
  'clangd',
  'mesonlsp', -- meson.build / meson.options; filetype `meson` ya lo detecta nvim
  'ts_ls',
  'tailwindcss',
  'cssls',
  'html',
  'emmet_language_server',
  'jsonls',
  'yamlls',
  'astro',
  'mdx_analyzer',
  -- `just` is the lspconfig name; the mason binary is called `just-lsp`.
  -- Neovim already detects the filetype out of the box and treesitter has a parser.
  'just',
}

require('mason').setup {}

-- `automatic_enable = false` es IMPORTANTE: en `true` mason-lspconfig habilita
-- CUALQUIER servidor instalado en mason, esté o no en `servers`. Eso arrancaba
-- un rust_analyzer extra que chocaba con el de rustaceanvim (dos clientes en el
-- mismo buffer -> diagnósticos y avisos duplicados).
require('mason-lspconfig').setup { automatic_enable = false }

-- `stylua` no es un servidor LSP, pero sí una herramienta que instala mason:
-- la pide conform para formatear Lua al guardar (hay .stylua.toml en el repo).
-- `stylua`, `oxfmt` and `biome` are not LSP servers, but they are the tools conform
-- and nvim-lint ask for (plugins/pack/format.lua). The last two are fallbacks: both
-- prefer the project's `node_modules` copy and only reach for these when missing.
require('mason-tool-installer').setup { ensure_installed = vim.list_extend(vim.deepcopy(servers), { 'stylua', 'oxfmt', 'biome', 'codelldb' }) }

vim.lsp.enable(servers)
vim.lsp.enable 'sourcekit' -- after/lsp/sourcekit.lua

-- rustaceanvim gestiona su propio rust-analyzer: no lleva `.setup()` ni pasa
-- por lspconfig, y por eso `rust_analyzer` NO está en `servers`.
-- Su configuración es esta tabla, y debe existir antes del primer buffer Rust.
vim.g.rustaceanvim = {
  server = {
    default_settings = {
      ['rust-analyzer'] = {
        check = { command = 'clippy' },
        cargo = { allFeatures = true },
      },
    },
    -- Sabueso: cada checkout o worktree compila en ~/.cache/sabueso/target/<carpeta>, la
    -- que fija su .env y que limpia el timer sabueso-limpieza (`just limpiar`). Sin esto
    -- rust-analyzer llenaba el target/ del repo (17 GB). Lo demás es lo de rustaceanvim por
    -- omisión (también lee el rust-analyzer.json del proyecto).
    settings = function(project_root, default_settings)
      local settings = require('rustaceanvim.config.server').load_rust_analyzer_settings(project_root, { default_settings = default_settings })
      local sabueso = vim.fs.normalize '~/developer/sabueso' .. '/'
      if project_root and vim.startswith(vim.fs.normalize(project_root) .. '/', sabueso) then
        local ra = settings['rust-analyzer'] or {}
        ra.cargo = ra.cargo or {}
        -- Subcarpeta propia: así el clippy de rust-analyzer no espera el lock de `just servicio`
        -- o `cargo test` (ni al revés).
        ra.cargo.targetDir = vim.fs.joinpath(vim.fs.normalize '~/.cache/sabueso/target', vim.fs.basename(vim.fs.normalize(project_root)), 'rust-analyzer')
        settings['rust-analyzer'] = ra
      end
      return settings
    end,
  },
}

require('crates').setup {
  completion = { crates = { enabled = true } },
  lsp = { enabled = true, actions = true, completion = true, hover = true },
}
