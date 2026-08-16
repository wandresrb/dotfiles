-- Sin `nvim-web-devicons`: los iconos los pone mini.icons, que ya suplanta ese
-- plugin con `mock_nvim_web_devicons()` (ver plugins/pack/mini.lua). mini se
-- carga antes que este archivo — va en la lista `ordered` de config/pack.lua —
-- asi que el mock ya esta puesto cuando bufferline lo pide.
vim.pack.add {
  { src = 'https://github.com/akinsho/bufferline.nvim' },
}

vim.o.termguicolors = true

require('bufferline').setup {
  options = { diagnostics = 'nvim_lsp', separator_style = 'slant' },
}

vim.keymap.set('n', ']b', '<cmd>BufferLineCycleNext<cr>', { desc = 'Buffer siguiente' })
vim.keymap.set('n', '[b', '<cmd>BufferLineCyclePrev<cr>', { desc = 'Buffer anterior' })
