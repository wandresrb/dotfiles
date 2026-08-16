-- On `<leader>U` and not `<leader>u`: lowercase is the toggle family
-- (plugins/pack/snacks.lua). Keeping it as a standalone mapping turned that key
-- into a prefix and added `timeoutlen` of lag to all eight `<leader>u*`.
return {
  'mbbill/undotree',
  cmd = { 'UndotreeToggle', 'UndotreePersistUndo' },
  keys = {
    { '<leader>U', '<cmd>UndotreeToggle<cr>', desc = 'Árbol de deshacer' },
  },
  init = function()
    vim.g.undotree_WindowLayout = 2
    vim.g.undotree_SetFocusWhenToggle = 1
  end,
}
