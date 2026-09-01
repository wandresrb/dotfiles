-- Ctrl-hjkl: moverse entre splits de nvim y panes de tmux de forma transparente.
--
-- christoomey/vim-tmux-navigator detecta automáticamente si el cursor está en el
-- borde de nvim y delega el foco a tmux con 'select-pane'. Fuera de tmux se comporta
-- como los saltos de ventana nativos de nvim (<C-w>h/j/k/l).

local map = vim.keymap.set

map('n', '<C-h>', '<cmd>TmuxNavigateLeft<cr>', { silent = true, desc = 'Navegar izquierda (split/pane)' })
map('n', '<C-j>', '<cmd>TmuxNavigateDown<cr>', { silent = true, desc = 'Navegar abajo (split/pane)' })
map('n', '<C-k>', '<cmd>TmuxNavigateUp<cr>', { silent = true, desc = 'Navegar arriba (split/pane)' })
map('n', '<C-l>', '<cmd>TmuxNavigateRight<cr>', { silent = true, desc = 'Navegar derecha (split/pane)' })
map('n', '<C-\\>', '<cmd>TmuxNavigatePrevious<cr>', { silent = true, desc = 'Navegar al pane anterior' })
