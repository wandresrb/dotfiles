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
			M.reveal(id, anchor)
		end
		return
	end
	termo.cmd("new-pane" .. util.here)
end

-- Un flotante escondido vuelve a su ventana, con la geometría que tenía.
-- anchor es un pane de esa ventana al que unirlo; sin él se busca uno.
function M.reveal(id, anchor)
	local home = api.get_option("@float_home", id)
	if anchor == nil then
		for _, p in ipairs(api.list_panes(home)) do
			if not p.floating then
				anchor = p.id
				break
			end
		end
	end
	if anchor == nil then
		return
	end
	local w, h, x, y = tostring(api.get_option("@float_geom", id) or ""):match("(%d+) (%d+) (%d+) (%d+)")
	local geom = w and (" -x " .. w .. " -y " .. h .. " -X " .. x .. " -Y " .. y) or ""
	termo.cmd("join-pane -d -s " .. id .. " -t " .. anchor)
	termo.cmd("break-pane -W -s " .. id .. geom)
end

-- Otro flotante aunque ya haya, y se pide el nombre (Esc lo deja como está).
-- El nombre es el título del pane: lo ven el borde y la lista de panes.
function M.new()
	termo.cmd("new-pane" .. util.here)
	termo.cmd([[command-prompt -p 'nombre del flotante' 'select-pane -T "%%"']])
end

-- Salta al siguiente flotante visible de la ventana y lo trae al frente.
function M.cycle()
	local win = api.eval("#{window_id}")
	local active = api.eval("#{pane_id}")
	local floating = {}
	for _, p in ipairs(api.list_panes(win)) do
		if p.floating then
			floating[#floating + 1] = p.id
		end
	end
	if #floating == 0 then
		return termo.ui.message("no hay flotantes visibles (Space f los muestra)")
	end
	local nxt = floating[1]
	for i, id in ipairs(floating) do
		if id == active then
			nxt = floating[i % #floating + 1]
		end
	end
	termo.cmd("select-pane -t " .. nxt .. " ; move-pane -P front -s " .. nxt)
end

return M
