-- Barra de estado: indicador de modo, tabs, rama de git y color del borde del
-- pane activo. Los colores salen del tema (config.theme deja la paleta en
-- state.palette y llama a apply()).
local api = termo.api
local util = require("config.util")
local state = util.state
local M = {}

-- Cada modo: etiqueta y la clave de color del tema. El borde del pane activo
-- cambia con el modo: es la señal que evita teclear x en el shell creyendo
-- que estás en NORMAL.
local modes = {
	root = { "INSERT", "green" },
	visual = { "VISUAL", "magenta" },
	locked = { "LOCKED", "red" },
	["mode-normal"] = { "NORMAL", "blue" },
	["mode-tab"] = { "TAB", "cyan" },
	["mode-resize"] = { "RESIZE", "yellow" },
	["mode-leader"] = { "SPACE", "accent" },
	["mode-g"] = { "g", "blue" },
	["mode-reg"] = { '"', "magenta" },
	["mode-yank"] = { "y", "magenta" },
	prefix = { "TMUX", "fg" },
}

local function palette()
	return state.palette or require("themes.kanagawa")
end

-- VISUAL no es una tabla: es root con el pane en copy mode. LOCKED tampoco:
-- es root con el C-a reenviado (config.extras).
function M.mode_of(key_table, in_mode)
	if key_table == "root" and state.locked then
		return modes.locked
	end
	if key_table == "root" and in_mode then
		return modes.visual
	end
	return modes[key_table] or { key_table:upper(), "red" }
end

-- Color del tema para una tabla de modo, y su etiqueta (config.whichkey los
-- usa para las pastillas de las entradas a modos).
function M.color(key_table)
	local m = modes[key_table] or modes.root
	return palette()[m[2]], m[1]
end

function M.paint(key_table, pane)
	state.key_table = key_table
	local in_mode = api.eval("#{pane_in_mode}", pane) == "1"
	local color = palette()[M.mode_of(key_table, in_mode)[2]]
	api.set_option("pane-active-border-style", "fg=" .. color)
end

termo.format.add("vimode", function()
	local p = palette()
	local m = M.mode_of(api.eval("#{client_key_table}"), api.eval("#{pane_in_mode}") == "1")
	return "#[bg=" .. p[m[2]] .. ",fg=" .. p.bg .. ",bold] " .. m[1] .. " #[default]"
end)

-- --- Barra de pistas ------------------------------------------------------------
-- M.hints[clave] = { grupo, ... }, cada grupo { {tecla, texto, destino?}, ... };
-- los llena config.modes. La clave es la tabla del modo, o "visual" y "locked"
-- (que son root). Solo lo esencial: el resto está en la ficha de ? .
--   acción: tecla en negrita del color del modo, texto apagado.
--   con destino (entra a otro modo): pastilla del color de ese modo, así se
--   distingue a primera vista de las acciones y enseña el color que tendrá.
-- Grupos separados por │.
M.hints = {}

function M.render(groups, color)
	local p = palette()
	color = color or p.accent
	local out = {}
	for _, group in ipairs(groups) do
		local entries = {}
		for _, h in ipairs(group) do
			local key, label, target = h[1], h[2], h[3]
			if target then
				entries[#entries + 1] = "#[bg=" .. M.color(target) .. ",fg=" .. p.bg .. ",bold] " ..
				    key .. " " .. label .. " #[default]"
			elseif key == "" then
				entries[#entries + 1] = "#[fg=" .. p.muted .. "]" .. label
			else
				entries[#entries + 1] = "#[fg=" .. color .. ",bold]" .. key .. "#[nobold,fg=" .. p.muted .. "] " .. label
			end
		end
		out[#out + 1] = table.concat(entries, "  ")
	end
	return table.concat(out, " #[fg=" .. p.surface .. "]│#[default] ") .. "#[default]"
end

-- Sustituye a la línea de termo.mode, que lista cada tecla suelta en orden
-- ASCII. state.line es la original, para las tablas sin pistas propias.
state.line = state.line or termo.mode.line
termo.mode.line = function(key_table)
	local p = palette()
	local key = key_table
	if key_table == "root" then
		key = state.locked and "locked" or api.eval("#{pane_in_mode}") == "1" and "visual" or "root"
	end
	local color = p[M.mode_of(key_table, key == "visual")[2]]
	-- Con la ficha de ayuda abierta la barra no repite sus teclas.
	if state.wk_open then
		return ""
	end
	if M.hints[key] then
		return M.render(M.hints[key], color)
	end
	return state.line(key_table)
end

-- Estado a la derecha de la línea del modo: a dónde vuelve C-a (en NORMAL) y
-- cuántos flotantes tiene escondidos esta ventana.
termo.format.add("ctx", function()
	local p, icons, parts = palette(), util.icons, {}
	-- Lo pendiente de vim: el contador (3 de 3j) y el registro ("a).
	local client = api.eval("#{client_name}")
	local count = require("config.counts").peek(client)
	local reg = require("config.registers").peek(client)
	if count or reg then
		parts[#parts + 1] = "#[fg=" .. p.yellow .. ",bold]" .. (reg and ('"' .. reg) or "") .. (count or "") .. "#[nobold]"
	end
	if api.eval("#{client_key_table}") == "mode-normal" then
		local back = api.get_option("@normal_back") or "root"
		local color, label = M.color(back)
		if back == "root" and api.eval("#{pane_in_mode}") == "1" then
			color, label = M.color("visual")
		end
		parts[#parts + 1] = "#[fg=" .. p.muted .. "]C-a " .. icons.back .. " #[fg=" .. color .. ",bold]" .. label .. "#[nobold]"
	end
	local hidden = require("config.floats").hidden(api.eval("#{window_id}"))
	if hidden > 0 then
		parts[#parts + 1] = "#[fg=" .. p.yellow .. "]" .. icons.float .. " " .. hidden ..
		    (hidden == 1 and " oculto" or " ocultos")
	end
	if #parts == 0 then
		return ""
	end
	return table.concat(parts, "   ") .. "#[default]   "
end)

-- Rama del repo en el que está el pane, subiendo desde su directorio. Se lee
-- .git/HEAD a mano: los formatos tienen 50 ms y no pueden lanzar git.
local function git_head(dir)
	while dir and dir ~= "" do
		local f = io.open(dir .. "/.git/HEAD")
		if f then
			local head = f:read("*l") or ""
			f:close()
			return head:match("refs/heads/(.*)") or head:sub(1, 7)
		end
		dir = dir:match("^(.*)/[^/]*$")
	end
end

M.git_head = git_head

termo.format.add("git_branch", function()
	local branch = git_head(api.eval("#{pane_current_path}"))
	if branch == nil then
		return ""
	end
	return "#[fg=" .. palette().magenta .. "]" .. util.icons.branch .. " " .. branch .. "  "
end)

-- Por debajo de este ancho la rama, la carpeta y la hora no se dibujan, para
-- no pisar las pistas; el estado (#{ctx}) sale siempre.
M.info_min_width = 160

-- Rama, carpeta y hora, a la derecha de la línea del modo.
function M.info(p)
	local icons = util.icons
	return "#{git_branch}#[fg=" .. p.muted .. "]" .. icons.folder .. " #{b:pane_current_path}  #[fg=" ..
	    p.clock .. ",bold]" .. icons.clock .. " %H:%M "
end

-- Línea 2 (abajo del todo): modo y pistas (o la paleta) a la izquierda,
-- info a la derecha. mode.setup y palette.setup la sobrescriben, así que
-- init.lua la vuelve a poner al final.
function M.set_line2(p)
	p = p or palette()
	-- Dentro de #{?c,a,b} las comas de los estilos se escapan como #,.
	local info = M.info(p):gsub(",", "#,")
	local line = "#{vimode} #{palette}#{hints}#[align=right]#{ctx}#{?#{e|>=:#{client_width}," ..
	    M.info_min_width .. "}," .. info .. ",}"
	-- -gu primero: la línea 1 (sesión y tabs) es la de tmux por defecto y así
	-- una recarga la repara si algo la pisó.
	termo.cmd("set -gu status-format ; set -g 'status-format[1]' " .. util.quote(line))
end

-- Línea 1: la sesión a la izquierda y las tabs a la derecha.
function M.apply(p)
	local o = termo.opt
	o.status_justify = "right"
	o.status_left_length = 40
	-- Sin fondo: con color parecía otra pastilla de modo.
	o.status_left = "#[fg=" .. p.fg .. "] " .. util.icons.session .. " #S#[default]"
	o.status_right = ""
	o.window_status_separator = ""
	o.window_status_format = "#[fg=" .. p.muted .. "] #I #W "
	o.window_status_current_format = "#[bg=" .. p.current .. ",fg=" .. p.bg .. ",bold] #I #W #[default]"
	o.window_status_activity_style = "fg=" .. p.yellow
	o.window_status_bell_style = "fg=" .. p.red .. ",bold"
	M.set_line2(p)
	M.paint(state.key_table or "root")
end

-- Dos eventos: cambiar de tabla (C-a, Esc...) y entrar o salir de copy mode
-- (V, y, arrastrar con el ratón), que no cambia la tabla pero sí el modo.
util.on("client-key-table-changed", function(ev)
	M.paint(ev.key_table)
end)
util.on("pane-mode-changed", function(ev)
	M.paint(state.key_table or "root", ev.pane)
end)

return M
