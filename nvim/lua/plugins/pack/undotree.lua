-- Árbol de deshacer NATIVO de nvim 0.12 (`:Undotree`), en vez de mbbill/undotree.
-- Viene en el runtime pero no se carga solo: hay que hacer `packadd`. Moverse por
-- el árbol cambia el undo en vivo. El mismo mapeo abre y cierra.
--
-- On `<leader>U` and not `<leader>u`: lowercase is the toggle family
-- (plugins/pack/snacks.lua). Keeping it as a standalone mapping turned that key
-- into a prefix and added `timeoutlen` of lag to all eight `<leader>u*`.
vim.keymap.set('n', '<leader>U', function()
  vim.cmd.packadd 'nvim.undotree'
  require('undotree').open { command = 'topleft 40vnew' }
end, { desc = 'Árbol de deshacer' })
