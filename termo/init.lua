-- termo: config de usuario (symlink de dotfiles/termo a ~/.config/termo).
-- Instala con: just termo-config
--
-- Se carga después de los defaults de termo (runtime/lua/termo/defaults.lua),
-- así que aquí solo va lo que cambia respecto a ellos. Los módulos están en
-- lua/config/ (~/.config/termo/lua está en package.path, como en nvim).

-- R en NORMAL vuelve a ejecutar este archivo: sin vaciar package.loaded,
-- require devolvería los módulos de la carga anterior.
for name in pairs(package.loaded) do
	if name:match("^config%.") or name:match("^themes%.") then
		package.loaded[name] = nil
	end
end

local util = require("config.util")
util.reset()

-- Desde 1 para que las tabs coincidan con las teclas 1..9 del modo TAB.
termo.opt.base_index = 1
termo.opt.pane_base_index = 1
-- Las tabs se llaman como tú digas: ni el shell ni el programa las renombran.
termo.opt.automatic_rename = false
termo.opt.allow_rename = false
-- Con las teclas vi de los defaults, Escape en un prompt (:, la paleta, el
-- buscador de proyectos) pasa al modo normal del prompt y hay que pulsarlo
-- dos veces. Con emacs un Escape cancela, como en la línea de comandos de vim.
termo.opt.status_keys = "emacs"

require("config.modes")
require("config.statusline")
require("config.whichkey")
require("config.theme").apply(require("config.theme").current())
require("config.yank")
require("config.projects").setup({ roots = { "~/repos" }, depth = 1 })
require("config.sessions")
require("config.extras")
require("config.commands")

-- Las dos líneas abajo: la 1 con la sesión y las tabs, y debajo del todo la
-- 2 con el modo y sus pistas (o la paleta) y la rama, carpeta y hora. La 2 se
-- vuelve a poner al final porque mode.setup y palette.setup la sobrescriben.
termo.opt.status_position = "bottom"
require("config.statusline").set_line2()

-- Debe quedar la última: Lua se detiene en el primer error, así que si no ves
-- este mensaje al recargar, algo falló antes (mira show-messages). pcall porque
-- al arrancar el servidor todavía no hay cliente y message() falla.
pcall(termo.ui.message, "init.lua cargado")
