-- Keymaps que NO dependen de ningún plugin.
--
-- Plugin ones live with their plugin: the picker in plugins/pack/picker.lua,
-- conform in plugins/pack/format.lua, trouble/flash/lazygit/ccc in their
-- plugins/lazy/ specs, and the diagnostic ones in config/diagnostics.lua.

local map = vim.keymap.set

map('i', 'jk', '<Esc>', { desc = 'Salir a Normal' })
map('n', '<Esc>', '<cmd>nohlsearch<cr>', { desc = 'Quitar resaltado' })
map('n', '<leader>w', '<cmd>w<cr>', { desc = 'Guardar archivo' })
map('n', '<leader>q', '<cmd>q<cr>', { desc = 'Cerrar ventana' })

-- Los Ctrl-hjkl de navegación viven en plugins/pack/zellij-nav.lua: dentro de
-- zellij cruzan a los panes vecinos, y fuera de él son los `<C-w>` de siempre.

map('v', 'J', ":m '>+1<cr>gv=gv", { desc = 'Bajar selección' })
map('v', 'K', ":m '<-2<cr>gv=gv", { desc = 'Subir selección' })

-- Mantener el cursor centrado al desplazar y al saltar entre coincidencias.
map('n', '<C-d>', '<C-d>zz')
map('n', '<C-u>', '<C-u>zz')
map('n', 'n', 'nzzzv')
map('n', 'N', 'Nzzzv')

map('x', '<leader>p', [["_dP]], { desc = 'Pegar sin sobrescribir el registro' })

-- Salir del modo terminal sin el incómodo <C-\><C-n>.
map('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Salir del modo terminal' })
