-- Resalta colores en el buffer y abre un picker con sliders sobre el color
-- bajo el cursor (Tab dentro del picker cambia RGB/HSL/...).
vim.pack.add { 'https://github.com/uga-rosa/ccc.nvim' }

require('ccc').setup {
  highlighter = {
    auto_enable = true,
    filetypes = { 'css', 'scss', 'sass', 'html', 'tsx', 'jsx', 'lua', 'typescript', 'javascript' },
  },
}

vim.keymap.set('n', '<leader>cc', '<cmd>CccPick<cr>', { desc = 'Picker de [c]olor [c]cc' })
