-- which-key para los modos: una ficha flotante con todas las teclas del modo,
-- agrupadas; las acciones como "tecla texto" y las entradas a otros modos como
-- pastillas del color de ese modo.
--
-- Sale sola si al entrar a un modo pasan M.delay ms sin pulsar nada (si ya
-- sabes la tecla, nunca la ves), y al momento con ? . Dentro de la ficha
-- cualquier tecla la cierra y se ejecuta en el modo; Esc y ? solo la cierran.
--
-- El popup se queda el teclado: un bash lee una tecla, la deja en un archivo
-- y sale; on_close vuelve a la tabla del modo y la reenvía con send-keys -K,
-- que pasa por las tablas del cliente como una pulsación real.
local api = termo.api
local util = require("config.util")
local state = util.state
local M = { delay = 500, cancel_to = { ["mode-leader"] = "mode-normal" } }

-- Fichas por tabla: grupos { título, { {tecla, texto, modo_destino?}, ... } }.
-- Con modo_destino la entrada se dibuja como pastilla del color de ese modo.
M.sheets = {
	["mode-normal"] = {
		{ "panes  (como Ctrl-w)", {
			{ "hjkl", "mover el foco" }, { "s", "split abajo" }, { "v", "split derecha" },
			{ "c q", "cerrar pane" }, { "o", "zoom (solo este)" }, { "=", "igualar tamaños" },
			{ "w W", "siguiente/anterior" }, { "Tab", "último pane" },
		} },
		{ "mover y tamaño", {
			{ "HJKL", "pane al borde" }, { "x", "intercambiar" }, { "r R", "rotar" },
			{ "T", "pane → tab nueva" }, { "+ -", "alto" }, { "< >", "ancho" }, { "_ |", "maximizar" },
		} },
		{ "tabs", { { "gt", "siguiente" }, { "gT", "anterior" }, { "3gt", "ir a la tab 3" } } },
		{ "como vim", {
			{ "3j 2w 5+", "contador" }, { "\"a", "registro (p y Y V)" },
		} },
		{ "copiar", {
			{ "V", "visual" }, { "p", "pegar" }, { "P", "elegir buffer" },
			{ "yp", "copiar la ruta" }, { "yb", "copiar la rama" }, { "Y", "copiar la pantalla" },
		} },
		{ "modos", {
			{ "␣", "LEADER", "mode-leader" }, { "i", "INSERT", "root" },
			{ "esc", "INSERT", "root" }, { "C-a", "último modo", "root" },
		} },
		{ "más", { { ":", "comando" }, { "\\", "tabla prefix tmux" }, { "?", "esta ayuda" } } },
		{ "comandos  (:)", {
			{ ":sp :vs", "split" }, { ":q :only", "cerrar / zoom" }, { ":tabnew", "tab nueva" },
			{ ":b", "ir a sesión" }, { ":colorscheme", "tema" }, { ":session", "sesiones" },
			{ ":layout", "save|load|list" }, { ":locked", "termo anidado" }, { ":pop :float", "popup / flotante" },
		} },
	},
	["mode-leader"] = {
		{ "buscar  (fzf)", {
			{ "o", "archivos" }, { "z", "carpetas" }, { "/", "scrollback" }, { "u", "urls, rutas, hashes" },
			{ "b", "panes y flotantes" }, { "y", "historial de copias" }, { "␣ p", "paleta" },
		} },
		{ "sesiones y flotantes", {
			{ "s", "sesiones" }, { "e", "scratch (se borra)" }, { "f", "ver/ocultar flotantes" },
			{ "n", "otro flotante" }, { "Tab", "siguiente flotante" }, { "F", "pane ⇄ flotante" },
		} },
		{ "layout", { { "a", "apilar" }, { "A", "siguiente en pila" }, { "l", "rotar layouts" }, { "m", "menú del pane" } } },
		{ "modos", { { "t", "TAB", "mode-tab" }, { "r", "RESIZE", "mode-resize" } } },
		{ "ayuda", { { "H", "temas de :help" }, { "h ?", "teclas de NORMAL" }, { "R", "recargar config" }, { "esc", "cancelar" } } },
	},
	["mode-tab"] = {
		{ "ir", { { "h l", "anterior/siguiente" }, { "1-9", "a la tab n.º" } } },
		{ "tabs", { { "H L", "mover" }, { "n", "nueva" }, { "x", "cerrar" }, { "r", "renombrar" } } },
		{ "modos", { { "esc", "NORMAL", "mode-normal" }, { "C-a", "NORMAL", "mode-normal" } } },
		{ "más", { { "?", "esta ayuda" } } },
	},
	["mode-resize"] = {
		{ "tamaño", { { "hjkl", "de 5 en 5" }, { "HJKL", "de 1 en 1" }, { "=", "igualar" } } },
		{ "modos", { { "esc", "NORMAL", "mode-normal" }, { "C-a", "NORMAL", "mode-normal" } } },
		{ "más", { { "?", "esta ayuda" } } },
	},
}

-- Una línea arriba de la ficha: para qué sirve el modo y cómo salir.
M.intro = {
	["mode-normal"] = "Las teclas de ventanas de nvim (Ctrl-w) sin repetir el Ctrl-w; Space abre el resto. " ..
	    "esc → INSERT · C-a → último modo",
	["mode-tab"] = "Las tabs son las ventanas de la sesión (línea de arriba, a la derecha). esc → NORMAL",
	["mode-resize"] = "Cambia el tamaño del pane activo. esc → NORMAL",
	["mode-leader"] = "Space: lo que no cabe en una tecla de NORMAL. Una tecla y vuelves a NORMAL.",
}

-- --- Dibujo ------------------------------------------------------------------

local function width(s)
	return select(2, s:gsub("[^\128-\191]", ""))
end

local function rgb(hex)
	return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end

local function fg(hex)
	return ("\27[38;2;%d;%d;%dm"):format(rgb(hex))
end

local function bg(hex)
	return ("\27[48;2;%d;%d;%dm"):format(rgb(hex))
end

local RESET, BOLD = "\27[0m", "\27[1m"

-- Cada entrada: el texto a pintar y su ancho en columnas.
local function cell(entry, key_w, p, color)
	local key, label, target = entry[1], entry[2], entry[3]
	if target then
		local tc = require("config.statusline").color(target)
		local text = " " .. key .. " " .. label .. " "
		return bg(tc) .. fg(p.bg) .. BOLD .. text .. RESET, width(text)
	end
	local pad = (" "):rep(key_w - width(key))
	return fg(color) .. BOLD .. key .. RESET .. pad .. " " .. fg(p.fg) .. label .. RESET,
	    key_w + 1 + width(label)
end

-- Los grupos en columnas repartidas a lo ancho de max_w (el espacio sobrante
-- va a los huecos entre columnas); si no caben, siguen en otra fila de
-- columnas. Devuelve las líneas y el alto que ocupan.
local function layout(groups, max_w, p, color)
	local cols = {}
	for _, g in ipairs(groups) do
		local key_w, col_w, cells = 0, width(g[1]), {}
		for _, e in ipairs(g[2]) do
			key_w = math.max(key_w, width(e[1]))
		end
		for _, e in ipairs(g[2]) do
			local text, w = cell(e, key_w, p, color)
			cells[#cells + 1] = { text, w }
			col_w = math.max(col_w, w)
		end
		cols[#cols + 1] = { title = g[1], cells = cells, w = col_w }
	end

	local gap, lines = 4, {}
	local i = 1
	while i <= #cols do
		local row, row_w = {}, 0
		while i <= #cols and (#row == 0 or row_w + gap + cols[i].w <= max_w) do
			row_w = row_w + (#row > 0 and gap or 0) + cols[i].w
			row[#row + 1] = cols[i]
			i = i + 1
		end
		local row_gap = gap
		if #row > 1 then
			row_gap = gap + math.floor((max_w - row_w) / (#row - 1))
		end
		local rows = 0
		for _, c in ipairs(row) do
			rows = math.max(rows, #c.cells)
		end
		if #lines > 0 then
			lines[#lines + 1] = ""
		end
		for r = 0, rows do
			local parts = {}
			for n, c in ipairs(row) do
				local text, w
				if r == 0 then
					text, w = fg(p.muted) .. c.title .. RESET, width(c.title)
				elseif c.cells[r] then
					text, w = c.cells[r][1], c.cells[r][2]
				else
					text, w = "", 0
				end
				local pad = n < #row and (" "):rep(c.w - w + row_gap) or ""
				parts[#parts + 1] = text .. pad
			end
			-- Un espacio de margen contra el borde izquierdo.
			lines[#lines + 1] = " " .. table.concat(parts)
		end
	end
	return lines, #lines
end

-- --- Popup -------------------------------------------------------------------

-- Lee una tecla y la escribe con el nombre que entiende send-keys.
local READ_KEY = [[
printf '\033[?25l'
cat "$1"
IFS= read -rsn1 k
case "$k" in
	'') k=Enter ;;
	' ') k=Space ;;
	$'\t') k=Tab ;;
	$'\x7f') k=BSpace ;;
	$'\x1b') k=Escape ;;
	$'\x01') k=C-a ;;
esac
printf '%s' "$k" > "$2"
]]

-- size = { cols, rows } del cliente. Hay que medirlo al pulsar la tecla: desde
-- el temporizador de arm() no hay cliente y #{client_width} no dice nada.
local function client_size()
	return { tonumber(termo.eval("#{client_width}")) or 80, tonumber(termo.eval("#{client_height}")) or 24 }
end

function M.open(key_table, client, size)
	local groups = M.sheets[key_table]
	if groups == nil or state.wk_open then
		return
	end
	local p = state.palette or require("themes.kanagawa")
	local color, label = require("config.statusline").color(key_table)
	size = size or client_size()
	local cols, rows = size[1], size[2]
	-- Casi todo el ancho, como los paneles de abajo de Zellij: una columna de
	-- margen a cada lado, el borde y un espacio de relleno por dentro.
	local pw = math.max(40, cols - 2)
	local lines = layout(groups, pw - 6, p, color)
	if M.intro[key_table] then
		table.insert(lines, 1, "")
		table.insert(lines, 1, " " .. fg(p.fg) .. M.intro[key_table] .. RESET)
	end
	local h = #lines

	local sheet, out = os.tmpname(), os.tmpname()
	local f = io.open(sheet, "w")
	if f == nil then
		return
	end
	f:write(table.concat(lines, "\n"))
	f:close()
	os.remove(out)

	-- Pegada encima de las dos líneas de estado.
	local ph = math.min(h + 2, rows - 2)
	state.wk_open = true
	-- Redibujar la barra: con la ficha abierta no repite sus teclas.
	termo.cmd("refresh-client -S -t " .. util.quote(client))
	termo.ui.popup({
		cmd = { "bash", "-c", READ_KEY, "whichkey", sheet, out },
		w = pw,
		h = ph,
		x = math.max(0, math.floor((cols - pw) / 2)),
		y = math.max(0, rows - 2 - ph),
		title = " " .. label .. " ",
		client = client,
		on_close = function()
			state.wk_open = false
			local k
			local r = io.open(out)
			if r then
				k = r:read("*a")
				r:close()
			end
			os.remove(sheet)
			os.remove(out)
			local back = "switch-client -c " .. util.quote(client) .. " -T " .. key_table ..
			    " ; refresh-client -S -t " .. util.quote(client)
			-- En las tablas de una sola tecla (Space) Esc cancela del todo.
			if k == "Escape" and M.cancel_to[key_table] then
				return termo.cmd("switch-client -c " .. util.quote(client) .. " -T " ..
				    M.cancel_to[key_table] .. " ; refresh-client -S -t " .. util.quote(client))
			end
			if k == nil or k == "" or k == "Escape" or k == "?" then
				return termo.cmd(back)
			end
			termo.cmd(back .. " ; send-keys -K -c " .. util.quote(client) .. " " .. util.quote(k))
		end,
	})
end

-- ? dentro de un modo: la ficha al momento.
function M.show(key_table)
	M.open(key_table, termo.eval("#{client_name}"))
end

-- Entrar a un modo por una tecla: la ficha sale si en M.delay ms no se pulsa
-- nada. Cada cambio de tabla (también el paso fugaz por root de cada tecla de
-- un modo) sube wk_seq y así cancela la espera.
function M.arm(key_table, client, size)
	key_table = key_table or termo.eval("#{client_key_table}")
	client = client or termo.eval("#{client_name}")
	size = size or client_size()
	if M.sheets[key_table] == nil then
		return
	end
	local seq = state.wk_seq or 0
	termo.defer(M.delay, function()
		if state.wk_seq == seq and state.key_table == key_table then
			M.open(key_table, client, size)
		end
	end)
end

util.on("client-key-table-changed", function()
	state.wk_seq = (state.wk_seq or 0) + 1
end)

return M
