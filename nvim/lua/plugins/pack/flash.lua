-- Saltar a cualquier sitio visible escribiendo 2 letras.
--
-- Flash se queda con `s`/`S`, sus teclas por defecto.
--
-- Ceder los `s`/`S` nativos no cuesta ninguna capacidad: son redundantes.
--   s  == cl        S  == cc        s (visual) == c
-- Lo que SÍ costaba era el default de mini.surround (`sa`/`sd`/`sr`...), que
-- convertía `s` en prefijo de 16 mapeos y metía un `timeoutlen` de espera en
-- cada pulsación. Por eso surround se movió a `gs` (ver plugins/pack/mini.lua):
-- así `s` es de flash y de nadie más.
vim.pack.add { 'https://github.com/folke/flash.nvim' }

require('flash').setup {}

vim.keymap.set({ 'n', 'x', 'o' }, 's', function() require('flash').jump() end, { desc = 'Flash' })
vim.keymap.set({ 'n', 'x', 'o' }, 'S', function() require('flash').treesitter() end, { desc = 'Flash Treesitter' })
