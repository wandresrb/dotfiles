-- Modo SESSION: S en NORMAL (o :session sin argumentos). La segunda línea de
-- estado es la lista de sesiones vivas, guardadas por resurrect y proyectos
-- sin sesión (cada tipo con su icono), navegable con j/k. Misma gramática que TAB:
-- n nueva, x cerrar, r renombrar; Enter va, Esc vuelve a NORMAL.
local api = termo.api
local util = require("config.util")
local projects = require("config.projects")
local quote = util.quote
local M = { items = {}, view = {}, sel = 1, filter = "" }

-- Qué hay en la lista y qué muestra según el filtro de /.
local function apply_filter()
	local view = {}
	if M.filter == "" then
		for _, item in ipairs(M.items) do
			view[#view + 1] = item
		end
	else
		local scored = {}
		for i, item in ipairs(M.items) do
			local score = api.fuzzy(M.filter, item.name)
			if score then
				scored[#scored + 1] = { item = item, score = score, order = i }
			end
		end
		table.sort(scored, function(a, b)
			if a.score ~= b.score then
				return a.score > b.score
			end
			return a.order < b.order
		end)
		for _, s in ipairs(scored) do
			view[#view + 1] = s.item
		end
	end
	M.view = view
	M.sel = math.max(1, math.min(M.sel, #view))
end

-- Redibujar la barra del cliente que abrió el modo. Con -c porque desde un
-- callback de termo.system no hay cliente por defecto.
local function redraw()
	if M.client then
		termo.cmd("refresh-client -S -t " .. quote(M.client))
	end
end

local function select_name(name)
	for i, item in ipairs(M.view) do
		if item.name == name then
			M.sel = i
			return
		end
	end
end

-- Relee sesiones y proyectos y mantiene elegida la misma si sigue ahí.
function M.reload(keep)
	projects.scan(function(items)
		M.items = items
		apply_filter()
		select_name(keep or M.current)
		redraw()
	end)
end

function M.open()
	M.client = termo.eval("#{client_name}")
	-- Medido ahora: la ficha de ayuda se arma desde el callback de find, sin cliente.
	M.size = { tonumber(termo.eval("#{client_width}")) or 80, tonumber(termo.eval("#{client_height}")) or 24 }
	M.current = termo.eval("#{session_name}")
	M.filter = ""
	projects.scan(function(items)
		M.items = items
		apply_filter()
		M.sel = 1
		select_name(M.current)
		termo.cmd("switch-client -c " .. quote(M.client) .. " -T mode-session")
		require("config.whichkey").arm("mode-session", M.client, M.size)
	end)
end

local function selected()
	return M.view[M.sel]
end

function M.move(delta)
	if #M.view > 0 then
		M.sel = (M.sel - 1 + delta) % #M.view + 1
	end
	redraw()
end

function M.edge(last)
	M.sel = last and #M.view or 1
	redraw()
end

-- Ir: viva → cambia; guardada → la revive y cambia; proyecto → la crea en su
-- directorio y cambia. Después, INSERT.
function M.go()
	local item = selected()
	if item == nil then
		return termo.cmd("switch-client -T root")
	end
	if item.kind == "saved" then
		local ok, err = termo.session.revive(item.name)
		if not ok then
			return termo.ui.message("sesión: %s", tostring(err))
		end
	elseif item.kind == "new" then
		termo.cmd("new-session -d -s " .. quote(item.name) .. " -c " .. quote(item.dir))
	end
	termo.cmd("switch-client -t " .. quote("=" .. item.name) .. " ; switch-client -T root")
end

function M.new()
	termo.ui.prompt("nueva sesión: ", function(text, done)
		if done ~= true or text == nil or text == "" then
			return
		end
		local name = text:gsub("[.:]", "_")
		termo.cmd("new-session -d -s " .. quote(name) .. " -c " .. quote(os.getenv("HOME")) ..
		    " ; switch-client -t " .. quote("=" .. name) .. " ; switch-client -T root")
	end)
end

-- Cerrar la viva elegida. La actual no: con detach-on-destroy el cliente se
-- desconectaría. resurrect conserva su archivo, así que queda como guardada.
function M.kill()
	local item = selected()
	if item == nil or item.kind ~= "live" then
		return termo.ui.message("sesión: solo se cierran las vivas (%s)", util.icons.live)
	end
	if item.name == M.current then
		return termo.ui.message("sesión: estás en %s; cámbiate antes de cerrarla", item.name)
	end
	termo.ui.confirm("¿Cerrar la sesión " .. item.name .. "?", function(yes)
		if yes then
			termo.cmd("kill-session -t " .. quote("=" .. item.name))
			M.reload()
		end
	end)
end

function M.rename()
	local item = selected()
	if item == nil or item.kind ~= "live" then
		return termo.ui.message("sesión: solo se renombran las vivas (%s)", util.icons.live)
	end
	termo.ui.prompt("renombrar: ", function(text, done)
		if done ~= true or text == nil or text == "" or text == item.name then
			return
		end
		local name = text:gsub("[.:]", "_")
		termo.cmd("rename-session -t " .. quote("=" .. item.name) .. " -- " .. quote(name))
		if item.name == M.current then
			M.current = name
		end
		M.reload(name)
	end, { input = item.name })
end

-- Olvidar una guardada: borra su archivo de resurrect.
function M.forget()
	local item = selected()
	if item == nil or item.kind ~= "saved" then
		return termo.ui.message("sesión: solo se olvidan las guardadas (%s)", util.icons.saved)
	end
	termo.session.del(item.name)
	M.reload()
end

-- / filtra escribiendo; Enter deja el filtro, Esc lo quita.
function M.search()
	termo.ui.prompt("/", function(text, done)
		M.filter = text or ""
		apply_filter()
		if text ~= nil and done ~= true then
			M.sel = 1
		end
	end, { incremental = true, input = M.filter })
end

-- Columnas que ocupa un texto de la barra: sin los #[estilos] y contando
-- caracteres UTF-8, no bytes (los iconos y ⏎ son de tres).
local function width(s)
	local plain = s:gsub("#%[[^%]]*%]", "")
	return select(2, plain:gsub("[^\128-\191]", ""))
end

-- Qué es cada grupo de la lista: sin esto, al entrar no se distingue una
-- sesión de una carpeta de ~/repos.
M.groups = { live = "activas", saved = "guardadas", new = "proyectos" }

-- La línea 2 en SESSION: la lista a la izquierda, las teclas a la derecha. La
-- lista enseña las que caben en el ancho del cliente, alrededor de la elegida.
function M.line(p, render)
	local statusline = require("config.statusline")
	local cols = tonumber(termo.eval("#{client_width}")) or 80
	local wide = cols >= statusline.info_min_width
	-- El │ final separa las teclas de la rama, carpeta y hora que van detrás,
	-- cuando el cliente es lo bastante ancho para dibujarlas. Con la ficha de
	-- ayuda abierta las teclas no se repiten aquí.
	local keys = ""
	if not util.state.wk_open then
		keys = render({
			{ { "⏎", "ir" }, { "n", "nueva" }, { "x", "cerrar" }, { "r", "renombrar" }, { "d", "olvidar" } },
			{ { "/", "buscar" }, { "?", "ayuda" } },
		})
	end
	keys = keys .. ((wide and keys ~= "") and (" #[fg=" .. p.surface .. "]│#[default] ") or " ")
	local icons = util.icons
	local marks = {
		live = "#[fg=" .. p.green .. "]" .. icons.live,
		saved = "#[fg=" .. p.yellow .. "]" .. icons.saved,
		new = "#[fg=" .. p.muted .. "]" .. icons.project,
	}
	-- Etiqueta del grupo delante de su primer elemento. Con filtro no: el
	-- orden es por coincidencia y los grupos se mezclan; quedan los iconos.
	local function group_label(i)
		local kind = M.view[i].kind
		if M.filter ~= "" or (i > 1 and M.view[i - 1].kind == kind) then
			return ""
		end
		local sep = i > 1 and ("#[fg=" .. p.surface .. "]│ ") or ""
		return sep .. "#[fg=" .. p.muted .. ",italics]" .. M.groups[kind] .. "#[noitalics,default] "
	end
	local function cell(i)
		local item = M.view[i]
		local name = item.name == M.current and ("#[bold]" .. item.name .. "#[nobold]") or item.name
		local text = marks[item.kind] .. "#[default] " .. name
		if i == M.sel then
			return group_label(i) .. "#[reverse] " .. text .. " #[noreverse]"
		end
		return group_label(i) .. " " .. text .. " "
	end

	local head = ""
	if M.filter ~= "" then
		head = "#[fg=" .. p.accent .. "]/" .. M.filter .. "#[default] "
	end
	if #M.view == 0 then
		return head .. "#[fg=" .. p.muted .. "]sin coincidencias#[default]#[align=right]" .. keys
	end

	-- "SESSION " a la izquierda, las teclas a la derecha, ‹ › y un margen; y si
	-- el cliente es ancho, la rama, carpeta y hora (config.statusline) también
	-- van a la derecha.
	local info = wide and width(termo.eval(statusline.info(p))) + 2 or 0
	local avail = cols - 9 - width(keys) - width(head) - info - 6
	local first, last = M.sel, M.sel
	local used = width(cell(M.sel))
	local grew = true
	while grew do
		grew = false
		if last < #M.view and used + width(cell(last + 1)) + 1 <= avail then
			last = last + 1
			used = used + width(cell(last)) + 1
			grew = true
		end
		if first > 1 and used + width(cell(first - 1)) + 1 <= avail then
			first = first - 1
			used = used + width(cell(first)) + 1
			grew = true
		end
	end

	local parts = {}
	parts[#parts + 1] = first > 1 and ("#[fg=" .. p.muted .. "]‹#[default]") or " "
	for i = first, last do
		parts[#parts + 1] = cell(i)
	end
	if last < #M.view then
		parts[#parts + 1] = "#[fg=" .. p.muted .. "]›#[default]"
	end
	return head .. table.concat(parts, " ") .. "#[align=right]" .. keys
end

termo.mode.define("session", {
	keys = {
		-- j a la izquierda, k a la derecha.
		j = { function() M.move(-1) end, "left" },
		k = { function() M.move(1) end, "right" },
		g = { function() M.edge(false) end, "first" },
		G = { function() M.edge(true) end, "last" },
		Enter = { function() M.go() end, "go", once = true },
		l = { function() M.go() end, "go", once = true },
		n = { function() M.new() end, "new" },
		x = { function() M.kill() end, "kill" },
		r = { function() M.rename() end, "rename" },
		d = { function() M.forget() end, "forget" },
		["/"] = { function() M.search() end, "search" },
		["?"] = { function() require("config.whichkey").show("mode-session") end, "help" },
	},
})
termo.keymap.set("mode-session", "Escape", util.to_normal("mode-session"), { note = "back" })
termo.keymap.set("mode-session", "C-a", util.to_normal("mode-session"), { note = "normal" })

termo.command.define("project", function()
	M.open()
end, { nargs = 0, desc = "Sesiones y proyectos  (S)" })

return M
