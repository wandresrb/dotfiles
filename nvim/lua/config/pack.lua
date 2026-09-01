-- ============================================================
-- vim.pack: bootstrap.
--
-- Simétrico a `config/lazy.lua`: aquí solo va la maquinaria del gestor
-- (qué se instala, build hooks, actualizar). Las CONFIGS de cada plugin viven
-- en `lua/plugins/pack/*.lua` y se cargan solas — añade un archivo ahí y ya
-- está, igual que en `lua/plugins/lazy/`.
-- ============================================================

local function gh(repo) return 'https://github.com/' .. repo end

local specs = {
  -- Temas. Se instalan los cinco; el activo lo decide `config/theme.lua` y lo
  -- aplica `plugins/pack/colorscheme.lua`. Cambiarlo NO requiere reinstalar.
  -- 'neovim' a secas es demasiado genérico como nombre de directorio.
  { src = gh 'rose-pine/neovim', name = 'rose-pine' },
  -- Ídem: 'nvim' a secas colisionaría con cualquier otro plugin así llamado.
  { src = gh 'catppuccin/nvim', name = 'catppuccin' },
  gh 'rebelot/kanagawa.nvim',
  gh 'gbprod/nord.nvim',
  gh 'ellisonleao/gruvbox.nvim',

  gh 'christoomey/vim-tmux-navigator',
  gh 'nvim-mini/mini.nvim',
  gh 'nvim-treesitter/nvim-treesitter',
  -- `version = 'main'` es OBLIGATORIO: la rama por defecto (master) es la vieja
  -- API, incompatible con el nvim-treesitter nuevo.
  { src = gh 'nvim-treesitter/nvim-treesitter-textobjects', version = 'main' },
  gh 'windwp/nvim-ts-autotag',
  gh 'neovim/nvim-lspconfig',
  gh 'mason-org/mason.nvim',
  gh 'mason-org/mason-lspconfig.nvim',
  gh 'WhoIsSethDaniel/mason-tool-installer.nvim',
  gh 'mrcjkb/rustaceanvim',
  gh 'saecki/crates.nvim',
  gh 'L3MON4D3/LuaSnip',
  gh 'rafamadriz/friendly-snippets',
  -- A semver range goes through `vim.version.range`, NOT as a string: with
  -- `version = '1.*'` vim.pack looks for a branch/tag by that literal name, finds
  -- nothing, and aborts the update of every plugin.
  { src = gh 'saghen/blink.cmp', version = vim.version.range '1.*' },
  -- plenary is not the picker's: todo-comments asks for it (see plugins/lazy/).
  gh 'nvim-lua/plenary.nvim',
  gh 'stevearc/conform.nvim',
  gh 'mfussenegger/nvim-lint',
  gh 'stevearc/oil.nvim',
  gh 'NMAC427/guess-indent.nvim',
  gh 'j-hui/fidget.nvim',
}

vim.pack.add(specs)

-- `vim.pack` has no `build = ...` like lazy.nvim: build hooks live in the
-- `PackChanged` autocmd of config/autocmd.lua, the only one in the repo.

-- ------------------------------------------------------------
-- Gestión
--
-- OJO con `<leader>pu`: abre una pestaña de confirmación y NO aplica nada
-- hasta que hagas `:w` ahí (`:q` descarta). Luego `:restart` para usar el
-- código nuevo.
-- ------------------------------------------------------------

vim.keymap.set('n', '<leader>pu', function() vim.pack.update() end, { desc = '[P]ack [U]pdate (confirma con :w)' })
vim.keymap.set('n', '<leader>pl', function()
  local lines = vim.tbl_map(function(p) return ('%-32s %s'):format(p.spec.name, p.active and 'activo' or 'inactivo') end, vim.pack.get())
  table.sort(lines)
  vim.notify(table.concat(lines, '\n'), vim.log.levels.INFO)
end, { desc = '[P]ack [L]ist' })

-- ------------------------------------------------------------
-- Carga de `lua/plugins/pack/*.lua`
--
-- La lista `ordered` existe porque el orden alfabético no vale: `mini` iría
-- antes que `textobjects`, y mini.ai necesita sus queries. Solo van aquí los
-- que tienen una dependencia real entre sí. Todo lo demás se carga después,
-- ordenado alfabéticamente para que sea determinista (`vim.fs.dir` no
-- garantiza ningún orden).
-- ------------------------------------------------------------

local ordered = {
  'treesitter', -- instala parsers y queries
  'textobjects', -- antes que mini: mini.ai lee sus queries
  'mini', -- registra los iconos que usan el picker y oil
  'completion', -- registra las capabilities en la config LSP '*'
  'lsp', -- hace el `vim.lsp.enable`, ya con esas capabilities
  'snacks', -- defines the `Snacks` global
  'picker', -- uses it: its mappings are `Snacks.picker.*`
}

local done = {}
for _, name in ipairs(ordered) do
  done[name] = true
  require('plugins.pack.' .. name)
end

local rest = {}
for entry, entry_type in vim.fs.dir(vim.fs.joinpath(vim.fn.stdpath 'config', 'lua', 'plugins', 'pack')) do
  local name = entry:match '^(.+)%.lua$'
  if (entry_type == 'file' or entry_type == 'link') and name and not done[name] then rest[#rest + 1] = name end
end
table.sort(rest)

for _, name in ipairs(rest) do
  require('plugins.pack.' .. name)
end
