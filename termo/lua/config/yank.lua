-- Yank y paste a lo vim. p y P están en config.modes; aquí va la vuelta tras
-- VISUAL: como en vim, después de y (o de salir de la selección) vuelves al
-- modo desde el que entraste. V en NORMAL deja en @visual_from el cliente que
-- entró; si la selección empezó arrastrando con el ratón en INSERT no hay
-- marca y se queda en INSERT.
local api = termo.api
local util = require("config.util")

local registers = require("config.registers")

util.on("pane-mode-changed", function(ev)
	if tostring(ev.mode_entered) ~= "0" then
		return
	end
	-- Si VISUAL se abrió con un registro ("aV), la selección copiada se llama así.
	registers.finish()
	local client = api.get_option("@visual_from")
	if client == nil or client == "" then
		return
	end
	api.set_option("@visual_from", "")
	termo.cmd("switch-client -c " .. util.quote(client) .. " -T mode-normal")
end)

-- Yanks sin seleccionar. set-buffer -w deja el texto en un buffer y en el
-- portapapeles del terminal por OSC 52. y entra a mode-yank (una sola tecla);
-- Y copia la pantalla visible del pane.
-- set-buffer no expande formatos: el texto se resuelve aquí.
local function yank(text, what)
	local reg = registers.take()
	if text == nil or text == "" then
		termo.ui.message("nada que copiar: " .. what)
	else
		termo.cmd("set-buffer -w" .. (reg and (" -b " .. reg) or "") .. " -- " .. util.quote(text) ..
		    " ; display-message " .. util.quote(what .. " copiada" .. (reg and (' en "' .. reg) or "")))
	end
	termo.cmd("switch-client -T mode-normal")
end

termo.mode.define("yank", {
	keys = {
		p = { function()
			yank(api.eval("#{pane_current_path}"), "ruta")
		end, "path", once = true },
		b = { function()
			yank(require("config.statusline").git_head(api.eval("#{pane_current_path}")), "rama")
		end, "branch", once = true },
	},
	leave = { "Escape" },
})
termo.keymap.set("mode-yank", "Any", "switch-client -T mode-normal", { note = "cancel" })
termo.keymap.set("mode-yank", "Escape", "switch-client -T mode-normal", { note = "cancel" })
require("config.statusline").hints["mode-yank"] = {
	{ { "p", "ruta" }, { "b", "rama" } },
	{ { "esc", "NORMAL", "mode-normal" } },
}
termo.keymap.set("mode-normal", "y", "switch-client -T mode-yank", { note = "yank…" })
termo.keymap.set("mode-normal", "Y", function()
	local buf = registers.take() or "_screen"
	termo.cmd("capture-pane -J -b " .. buf .. " ; set-buffer -w -a -b " .. buf ..
	    " '' ; display-message 'pantalla copiada' ; switch-client -T mode-normal")
end, { note = "yank pantalla" })

termo.palette.add("Pegar el último buffer  (p)", "paste-buffer -p")
termo.palette.add("Elegir buffer para pegar  (P)", "choose-buffer -Z")
