-- Aplica el tema que marque `config/theme.lua`.
--
-- Los cinco temas están instalados (ver config/pack.lua), pero solo se hace el
-- `setup()` del activo: los otros cuatro se quedan sin cargar y no cuestan
-- arranque.

local theme = require 'config.theme'

vim.o.background = 'dark'

-- Cada entrada deja su plugin listo para que el `colorscheme` de abajo funcione.
-- Las variantes (wave, mocha, main...) se eligen aquí, no en el nombre del slug.
--
-- Ninguno lleva `transparent`: el fondo lo pinta el terminal con esta misma
-- paleta, así que dejar que nvim ponga el suyo evita el salto de tono al entrar
-- y salir del editor.
local setups = {
  kanagawa = function() require('kanagawa').setup { theme = 'wave' } end,
  catppuccin = function() require('catppuccin').setup { flavour = 'mocha' } end,
  nord = function() require('nord').setup {} end,
  -- `contrast` solo admite 'hard', 'soft' o ''. Con cualquier otra cosa (p.ej.
  -- 'medium') gruvbox no resuelve el fondo y deja `Normal` sin bg.
  gruvbox = function() require('gruvbox').setup { contrast = '' } end,
  ['rose-pine'] = function() require('rose-pine').setup { variant = 'main' } end,
}

local setup = setups[theme.slug]
if setup then
  local ok, err = pcall(setup)
  if not ok then vim.notify(('tema %s: setup falló\n%s'):format(theme.slug, err), vim.log.levels.WARN) end
end

local ok, err = pcall(vim.cmd.colorscheme, theme.colorscheme)
if not ok then vim.notify(('tema %s (%s) no se pudo aplicar\n%s'):format(theme.slug, theme.colorscheme, err), vim.log.levels.ERROR) end
