-- Yank y paste a lo vim. p y P están en config.modes; aquí va la vuelta tras
-- VISUAL: como en vim, después de y (o de salir de la selección) vuelves al
-- modo desde el que entraste. V en NORMAL deja en @visual_from el cliente que
-- entró; si la selección empezó arrastrando con el ratón en INSERT no hay
-- marca y se queda en INSERT.
local api = termo.api
local util = require("config.util")

util.on("pane-mode-changed", function(ev)
	if tostring(ev.mode_entered) ~= "0" then
		return
	end
	local client = api.get_option("@visual_from")
	if client == nil or client == "" then
		return
	end
	api.set_option("@visual_from", "")
	termo.cmd("switch-client -c " .. util.quote(client) .. " -T mode-normal")
end)

termo.palette.add("Pegar el último buffer  (p)", "paste-buffer -p")
termo.palette.add("Elegir buffer para pegar  (P)", "choose-buffer -Z")
