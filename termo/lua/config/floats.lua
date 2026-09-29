-- Flotantes a lo Zellij: un toggle por ventana. Si hay flotantes se ocultan,
-- si hay ocultos vuelven, y si no hay ninguno se crea uno. El core no sabe
-- ocultar un pane, así que ocultar es moverlo a la sesión _floats: el proceso
-- (bun dev) sigue vivo y @float_home recuerda a qué ventana vuelve. Al volver,
-- join-pane + break-pane -W. La geometría va en @float_geom porque el core
-- solo la recuerda mientras el pane no sale de su ventana; -x/-y/-X/-Y cuentan
-- el borde, de ahí el ±1/2.
local api = termo.api
local util = require("config.util")
local M = {}

M.STASH = "_floats"

local function stashed(win)
	local found = {}
	-- Por id y no por nombre: con un cliente, list_windows("_floats") busca
	-- antes una ventana con ese nombre y deja "can't find window" en pantalla.
	local sid = util.session_id(M.STASH)
	if sid == nil then
		return found
	end
	for _, w in ipairs(api.list_windows(sid)) do
		for _, p in ipairs(api.list_panes(w.id)) do
			if api.get_option("@float_home", p.id) == win then
				found[#found + 1] = p.id
			end
		end
	end
	return found
end

-- Cuántos flotantes de la ventana están escondidos (para la barra).
function M.hidden(win)
	return #stashed(win)
end

function M.toggle()
	local win = api.eval("#{window_id}")
	local shown, anchor = {}, nil
	for _, p in ipairs(api.list_panes(win)) do
		if p.floating then
			shown[#shown + 1] = p.id
		elseif anchor == nil then
			anchor = p.id
		end
	end
	if #shown > 0 then
		if not util.session_exists(M.STASH) then
			-- tail mantiene viva la sesión cuando no queda nada escondido;
			-- resurrect off para que no se guarde ni se reviva.
			termo.cmd("new-session -d -s " .. M.STASH .. " -n idle 'exec tail -f /dev/null'")
			termo.cmd("set -t " .. M.STASH .. " resurrect off")
		end
		for _, id in ipairs(shown) do
			local g = api.eval("#{e|+:#{pane_width},2} #{e|+:#{pane_height},2} " ..
			    "#{e|-:#{pane_left},1} #{e|-:#{pane_top},1}", id)
			termo.cmd("set -p -t " .. id .. " @float_home " .. win)
			termo.cmd("set -p -t " .. id .. " @float_geom '" .. g .. "'")
			termo.cmd("break-pane -d -s " .. id .. " -t " .. M.STASH .. ":")
		end
		return
	end
	local hidden = stashed(win)
	if #hidden > 0 then
		for _, id in ipairs(hidden) do
			local w, h, x, y = tostring(api.get_option("@float_geom", id) or ""):match("(%d+) (%d+) (%d+) (%d+)")
			local geom = w and (" -x " .. w .. " -y " .. h .. " -X " .. x .. " -Y " .. y) or ""
			termo.cmd("join-pane -d -s " .. id .. " -t " .. anchor)
			termo.cmd("break-pane -W -s " .. id .. geom)
		end
		return
	end
	termo.cmd("new-pane" .. util.here)
end

return M
