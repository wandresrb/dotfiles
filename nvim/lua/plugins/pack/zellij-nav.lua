-- Ctrl-hjkl: moverse entre splits de nvim y panes de zellij sin distinguirlos.
--
-- Al llegar al borde de nvim, el plugin llama a `zellij action move-focus` por
-- CLI. Al ser una llamada de línea de comandos y no un atajo, funciona con
-- zellij en modo `locked` — que es el modo por defecto de nuestra config
-- (dotfiles/zellij/config.kdl) precisamente para que zellij no robe teclas.
--
-- La vuelta desde un pane que NO es nvim (una shell, por ejemplo) se hace con
-- Alt-hjkl, que zellij sí atiende estando en locked.

local map = vim.keymap.set

-- Fuera de zellij el plugin no pinta nada: se dejan los saltos de ventana
-- nativos para que Ctrl-hjkl siga haciendo lo mismo en cualquier terminal.
if vim.env.ZELLIJ == nil then
  map('n', '<C-h>', '<C-w>h', { desc = 'Ventana izquierda' })
  map('n', '<C-j>', '<C-w>j', { desc = 'Ventana abajo' })
  map('n', '<C-k>', '<C-w>k', { desc = 'Ventana arriba' })
  map('n', '<C-l>', '<C-w>l', { desc = 'Ventana derecha' })
  return
end

require('zellij-nav').setup()

map('n', '<C-h>', '<cmd>ZellijNavigateLeftTab<cr>', { silent = true, desc = 'Ventana/pane izquierda' })
map('n', '<C-j>', '<cmd>ZellijNavigateDown<cr>', { silent = true, desc = 'Ventana/pane abajo' })
map('n', '<C-k>', '<cmd>ZellijNavigateUp<cr>', { silent = true, desc = 'Ventana/pane arriba' })
map('n', '<C-l>', '<cmd>ZellijNavigateRightTab<cr>', { silent = true, desc = 'Ventana/pane derecha' })
