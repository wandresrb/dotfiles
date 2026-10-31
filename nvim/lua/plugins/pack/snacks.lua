vim.pack.add { { src = 'https://github.com/folke/snacks.nvim' } }

-- `explorer` is DISABLED on purpose, not by oversight: the file explorer is oil
-- (plugins/pack/oil.lua), which claims netrw's slot through
-- `default_file_explorer`, and snacks.explorer claimed the same one.
--
-- The picker IS enabled; its mappings and the LSP `gr*` live in
-- plugins/pack/picker.lua, loaded right after (the `ordered` list in
-- config/pack.lua). `ui_select` routes `vim.ui.select` to the picker, so code
-- actions and the rest of the LSP menus come out through it too.
require('snacks').setup {
  -- Turns treesitter and the LSP off on huge files. Genuinely needed: the
  -- nvim-dios data stores go past 60 MB and opening one froze the editor.
  bigfile = { enabled = true },
  dashboard = { enabled = true },
  indent = { enabled = true },
  lazygit = { enabled = true },
  notifier = { enabled = true },
  picker = { enabled = true, ui_select = true },
  quickfile = { enabled = true },
  scratch = { enabled = true },
  zen = { enabled = true },
}

vim.keymap.set('n', '<leader>tt', function() Snacks.terminal.toggle() end, { desc = 'Terminal integrada' })
vim.keymap.set('n', '<leader>.', function() Snacks.scratch() end, { desc = 'Buffer de pruebas' })
vim.keymap.set('n', '<leader>z', function() Snacks.zen() end, { desc = 'Modo zen' })

-- lazygit en un flotante (reemplaza a kdheepak/lazygit.nvim). El binario se instala
-- con `just lazygit` (just/cli-tools.just).
vim.keymap.set('n', '<leader>gg', function() Snacks.lazygit() end, { desc = 'LazyGit' })
vim.keymap.set('n', '<leader>gf', function() Snacks.lazygit.log_file() end, { desc = 'LazyGit: historial del archivo' })

-- `:bdelete` takes the window holding the buffer down with it; these do not.
vim.keymap.set('n', '<leader>bd', function() Snacks.bufdelete() end, { desc = '[B]uffer: cerrar' })
vim.keymap.set('n', '<leader>bo', function() Snacks.bufdelete.other() end, { desc = '[B]uffer: cerrar los demás' })

-- The `<leader>u*` toggles. `Snacks.toggle` already brings state, notification and
-- which-key registration; here they only get a key.
Snacks.toggle.inlay_hints():map '<leader>uh'
Snacks.toggle.diagnostics():map '<leader>ud'
Snacks.toggle.line_number():map '<leader>ul'
Snacks.toggle.treesitter():map '<leader>uT'
Snacks.toggle.zen():map '<leader>uz'
Snacks.toggle.option('wrap', { name = 'Ajuste de línea' }):map '<leader>uw'
Snacks.toggle.option('spell', { name = 'Ortografía' }):map '<leader>us'
-- `conceal` matters now that render-markdown paints the lessons: at 2 it hides the
-- markup, at 0 it shows it so you can edit it.
Snacks.toggle.option('conceallevel', { off = 0, on = 2, name = 'Conceal' }):map '<leader>uc'
