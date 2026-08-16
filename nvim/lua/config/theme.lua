-- Tema activo, compartido con alacritty, zellij y ghostty.
--
-- NO edites esto a mano: `just theme <slug>` reescribe la línea del slug aquí y
-- las equivalentes en las otras tres herramientas, para que las cuatro capas
-- (terminal -> multiplexor -> editor) vayan siempre a juego.
--
-- Slugs válidos: kanagawa | catppuccin | nord | gruvbox | rose-pine

local slug = 'kanagawa'

-- Slug canónico -> nombre real del colorscheme en nvim, que casi nunca coincide.
local colorschemes = {
  kanagawa = 'kanagawa-wave',
  catppuccin = 'catppuccin-mocha',
  nord = 'nord',
  gruvbox = 'gruvbox',
  ['rose-pine'] = 'rose-pine-main',
}

return {
  slug = slug,
  colorscheme = colorschemes[slug],
  slugs = vim.tbl_keys(colorschemes),
}
