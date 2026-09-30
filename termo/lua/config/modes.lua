-- Modos a lo vim. INSERT es la tabla root: todo va al pane y solo Ctrl-a sale
-- de ahí. Es el locked de Zellij hecho modo por defecto, para que Escape y los
-- Ctrl de nvim no se pierdan nunca. NORMAL es donde se maneja el multiplexor.
--
-- Sin prefijo: si C-a fuera el prefijo, tmux lo miraría antes que la tabla
-- root y nunca llegaría al binding que entra en NORMAL. La tabla prefix de
-- tmux sigue a mano con \ desde NORMAL.
local util = require("config.util")
local here, to_normal = util.here, util.to_normal
local counts = require("config.counts")
local registers = require("config.registers")
local counted = counts.counted

termo.opt.prefix = "None"
termo.opt.prefix2 = "None"
termo.keymap.root("C-a", to_normal("root"), { note = "normal mode" })

-- Atajos sin salir de INSERT, como la capa Alt de Zellij. Alt y no Ctrl:
-- Ctrl-h/j/k/l son de bash y de nvim (vim-tmux-navigator). En bash solo se
-- pierden Alt-l (downcase-word) y Alt-f (forward-word).
termo.keymap.root("M-h", "select-pane -L", { note = "pane izquierda" })
termo.keymap.root("M-j", "select-pane -D", { note = "pane abajo" })
termo.keymap.root("M-k", "select-pane -U", { note = "pane arriba" })
termo.keymap.root("M-l", "select-pane -R", { note = "pane derecha" })
termo.keymap.root("M-f", function()
	require("config.floats").toggle()
end, { note = "ver/ocultar flotantes" })

-- "always" y no "mode": con "mode" la barra pasa de una a dos líneas al entrar
-- en un modo, el pane pierde una fila y eso borra la selección de copy mode
-- (y redimensiona nvim en cada C-a). Así la segunda línea está siempre, vacía
-- en INSERT, y solo cambia su contenido.
termo.mode.setup({ hints = "always" })

-- Las acciones que viven en otro módulo lo cargan al pulsar la tecla, así el
-- orden de los require en init.lua no importa.
local function call(module, fn)
	return function()
		require(module)[fn]()
	end
end

-- Entrar a una tabla de un solo uso (g, líder, y): la ficha de ayuda sale si
-- no se pulsa nada en M.delay ms.
local function enter(t)
	return "switch-client -T " .. t .. " ; " .. util.arm(t)
end

-- NORMAL es el Ctrl-w de nvim sin tener que repetirlo: las teclas de ventanas
-- son las mismas (hjkl foco, s v split, c q cerrar, o solo este, = _ | + - < >
-- tamaño, HJKL al borde, x r R w W movimientos, T a una tab nueva). Todo lo
-- demás va detrás del líder (Space), como en una config de nvim. p es pegar,
-- como en vim; el pane anterior (Ctrl-w p) es Tab.
-- once: la acción no vuelve a NORMAL por su cuenta (sale a INSERT o a otra
-- tabla), así que su rhs dice a dónde va.
termo.mode.define("normal", {
	keys = {
		-- Con contador (3j, 2w, 5+): counted() repite la acción.
		h = { counted("select-pane -L"), "←" },
		j = { counted("select-pane -D"), "↓" },
		k = { counted("select-pane -U"), "↑" },
		l = { counted("select-pane -R"), "→" },
		s = { "split-window -v" .. here, "split" },
		v = { "split-window -h" .. here, "vsplit" },
		c = { "kill-pane", "close" },
		q = { "kill-pane", "close" },
		-- Ctrl-w o cierra los demás; aquí es zoom, que se deshace.
		o = { "resize-pane -Z", "only (zoom)" },
		["="] = { "select-layout -E", "equalize" },
		["_"] = { "resize-pane -y 100%", "max height" },
		["|"] = { "resize-pane -x 100%", "max width" },
		["+"] = { function() termo.cmd("resize-pane -D " .. counts.take()) end, "taller" },
		["-"] = { function() termo.cmd("resize-pane -U " .. counts.take()) end, "shorter" },
		[">"] = { function() termo.cmd("resize-pane -R " .. counts.take()) end, "wider" },
		["<"] = { function() termo.cmd("resize-pane -L " .. counts.take()) end, "narrower" },
		-- join-pane -f: el pane entero al borde de la ventana. El destino solo
		-- tiene que ser otro pane; con uno solo falla y no hace nada.
		H = { "join-pane -f -h -b -t ':.+'", "to left" },
		J = { "join-pane -f -v -t ':.+'", "to bottom" },
		K = { "join-pane -f -v -b -t ':.+'", "to top" },
		L = { "join-pane -f -h -t ':.+'", "to right" },
		x = { counted("swap-pane -D"), "exchange" },
		r = { counted("rotate-window"), "rotate" },
		R = { counted("rotate-window -D"), "rotate back" },
		w = { counted("select-pane -t ':.+'"), "next" },
		W = { counted("select-pane -t ':.-'"), "prev" },
		-- Tab: el último pane (Ctrl-w p).
		Tab = { "last-pane", "last pane" },
		-- Un registro: una tecla más y vuelve a NORMAL.
		['"'] = { "switch-client -T mode-reg", "register…", once = true },
		T = { "break-pane", "to tab" },
		g = { enter("mode-g"), "g…", once = true },
		-- Copy mode ya es vi; se sale de NORMAL porque en una tabla de modo
		-- las teclas no llegarían a copy-mode-vi. @visual_from dice a qué
		-- cliente devolver a NORMAL cuando termine (config.yank).
		V = { function()
			registers.hold(termo.eval("#{client_name}"))
			termo.cmd("set -gF @visual_from '#{client_name}' ; switch-client -T root ; copy-mode")
		end, "visual", once = true },
		-- p con contador (3p) y con registro ("ap).
		p = { function()
			local reg = registers.take()
			local cmd = "paste-buffer -p" .. (reg and (" -b " .. reg) or "")
			local n = math.min(counts.take(), 99)
			local parts = {}
			for i = 1, n do
				parts[i] = cmd
			end
			termo.cmd(table.concat(parts, " ; ") .. " ; switch-client -T root")
		end, "paste", once = true },
		-- choose-buffer es un modo del pane: sus teclas solo llegan desde root.
		P = { "switch-client -T root ; choose-buffer -Z", "buffers", once = true },
		Space = { enter("mode-leader"), "leader…", once = true },
		-- -b: sin él command-prompt espera al Enter y la vuelta a NORMAL que
		-- añade el modo corre después del comando, pisando a los que cambian
		-- de modo (:locked, :project). Así la vuelta ocurre al abrir el prompt,
		-- que se queda las teclas, y al terminar sigues en NORMAL como en vim.
		[":"] = { "command-prompt -b", "cmd" },
		["?"] = { function()
			require("config.whichkey").show("mode-normal")
		end, "help" },
		["\\"] = { "switch-client -T prefix", "tmux", once = true },
		i = { "switch-client -T root", "insert", once = true },
		-- C-a en NORMAL vuelve al último modo; lo reescribe to_normal() al
		-- entrar. root con el pane en copy mode es VISUAL.
		["C-a"] = { "switch-client -T root", "back", once = true },
	},
})

-- Tablas de una sola tecla (g, líder, y): hacen su acción y vuelven a NORMAL;
-- cualquier otra tecla o Escape cancela. mode.define ata un Any que se queda en
-- la tabla, y aquí se pisa.
local function one_shot(name, keys)
	termo.mode.define(name, { keys = keys, leave = { "Escape" } })
	local t = "mode-" .. name
	termo.keymap.set(t, "Any", "switch-client -T mode-normal", { note = "cancel" })
	termo.keymap.set(t, "Escape", "switch-client -T mode-normal", { note = "cancel" })
end

local to_n = " ; switch-client -T mode-normal"

-- g: gt y gT, las tabs de vim (las ventanas de tmux).
-- Como en vim: Ngt va a la tab N y gt sin número a la siguiente; NgT retrocede
-- N tabs.
one_shot("g", {
	t = { function()
		local n, given = counts.take()
		termo.cmd((given and ("select-window -t :" .. n) or "next-window") .. to_n)
	end, "next tab", once = true },
	T = { function()
		termo.cmd(counts.repeated("previous-window") .. to_n)
	end, "prev tab", once = true },
})

-- Los dígitos del contador. El 0 solo cuenta si ya hay un número empezado.
for d = 0, 9 do
	termo.keymap.set("mode-normal", tostring(d), function()
		counts.push(d)
		termo.cmd("switch-client -T mode-normal")
	end, { note = "count" })
end

-- " + letra elige el registro.
local function letter_table(name, fn, letters)
	termo.mode.define(name, { keys = {}, leave = { "Escape" } })
	local t = "mode-" .. name
	for _, l in ipairs(letters) do
		termo.keymap.set(t, l, function()
			fn(l)
			termo.cmd("switch-client -T mode-normal")
		end, { note = l })
	end
	termo.keymap.set(t, "Any", "switch-client -T mode-normal", { note = "cancel" })
	termo.keymap.set(t, "Escape", "switch-client -T mode-normal", { note = "cancel" })
end
local reg_letters = {}
for c in ("abcdefghijklmnopqrstuvwxyz0123456789"):gmatch(".") do
	reg_letters[#reg_letters + 1] = c
end
letter_table("reg", registers.select, reg_letters)

-- Líder: Space desde NORMAL. Lo que en vim sería una tecla suelta con otro
-- significado (f, a, e, m, S…) vive aquí. stay = false: la acción decide a
-- dónde va (f sale a INSERT, h abre la ficha).
local function lua(fn, stay)
	return function()
		fn()
		if stay ~= false then
			termo.cmd("switch-client -T mode-normal")
		end
	end
end
local function palette()
	termo.palette.open()
end
local function help()
	require("config.whichkey").show("mode-normal")
end
one_shot("leader", {
	Space = { lua(palette), "palette", once = true },
	p = { lua(palette), "palette", once = true },
	s = { call("config.sessions", "open"), "sessions", once = true },
	e = { lua(call("config.extras", "scratch")), "scratch", once = true },
	f = { lua(function()
		require("config.floats").toggle()
		termo.cmd("switch-client -T root")
	end, false), "floats", once = true },
	F = { "if -F '#{pane_floating_flag}' { join-pane -h -t '{top-left}' } { break-pane -W }" .. to_n, "pane ⇄ float", once = true },
	a = { "stack-pane" .. to_n, "stack", once = true },
	A = { "stack-pane -n" .. to_n, "stack next", once = true },
	l = { lua(call("config.extras", "layout_swap")), "layouts", once = true },
	m = { lua(call("config.extras", "pane_menu")), "pane menu", once = true },
	t = { "switch-client -T mode-tab ; " .. util.arm("mode-tab"), "TAB", once = true },
	r = { "switch-client -T mode-resize ; " .. util.arm("mode-resize"), "RESIZE", once = true },
	R = { "run-lua -f '" .. util.init .. "'" .. to_n, "reload", once = true },
	-- Otro flotante aunque ya haya (pide el nombre) y saltar entre los visibles.
	n = { lua(call("config.floats", "new")), "new float", once = true },
	Tab = { lua(call("config.floats", "cycle")), "next float", once = true },
	-- Pickers de fzf (config.pickers).
	o = { lua(call("config.pickers", "files")), "files", once = true },
	z = { lua(call("config.pickers", "dirs")), "folders", once = true },
	["/"] = { lua(call("config.pickers", "scrollback")), "scrollback", once = true },
	u = { lua(call("config.pickers", "find")), "urls & paths", once = true },
	b = { lua(call("config.pickers", "panes")), "panes & floats", once = true },
	y = { lua(call("config.pickers", "buffers")), "copy history", once = true },
	H = { lua(function()
		require("config.help").open()
	end), "help topics", once = true },
	h = { lua(help, false), "help", once = true },
	["?"] = { lua(help, false), "help", once = true },
})

local mouse = require("config.mouse")
mouse.apply("mode-normal")

-- TAB: las ventanas de tmux son las tabs. Se queda en el modo para encadenar
-- (ir, mover, crear) y Escape vuelve a NORMAL. rename no sale del modo: el
-- prompt se queda las teclas antes que la tabla del modo.
termo.mode.define("tab", {
	keys = {
		h = { "previous-window", "prev" },
		l = { "next-window", "next" },
		H = { "swap-window -t -1 ; select-window -t -1", "move ←" },
		L = { "swap-window -t +1 ; select-window -t +1", "move →" },
		-- Sin nombre automático: la tab nace como "tab" y se pide el nombre;
		-- Escape en el prompt la deja así.
		n = { "new-window -n tab" .. here .. " ; command-prompt -p 'nombre' 'rename-window -- %%'", "new" },
		x = { "kill-window", "close" },
		r = { "command-prompt -I '#W' 'rename-window -- %%'", "rename" },
		["?"] = { function()
			require("config.whichkey").show("mode-tab")
		end, "help" },
	},
})
-- 1..9 fuera de keys: la barra de termo pondría nueve entradas sueltas.
for n = 1, 9 do
	termo.keymap.set("mode-tab", tostring(n), "select-window -t :" .. n .. " ; switch-client -T mode-tab")
end
termo.keymap.set("mode-tab", "Escape", to_normal("mode-tab"), { note = "back" })
termo.keymap.set("mode-tab", "C-a", to_normal("mode-tab"), { note = "normal" })
mouse.apply("mode-tab")

termo.mode.define("resize", {
	keys = {
		h = { "resize-pane -L 5", "←" },
		j = { "resize-pane -D 5", "↓" },
		k = { "resize-pane -U 5", "↑" },
		l = { "resize-pane -R 5", "→" },
		H = { "resize-pane -L 1", "← 1" },
		J = { "resize-pane -D 1", "↓ 1" },
		K = { "resize-pane -U 1", "↑ 1" },
		L = { "resize-pane -R 1", "→ 1" },
		["="] = { "select-layout -E", "equalize" },
		["?"] = { function()
			require("config.whichkey").show("mode-resize")
		end, "help" },
	},
})
-- Pila de modos: Escape en resize vuelve a NORMAL, no a INSERT.
termo.keymap.set("mode-resize", "Escape", to_normal("mode-resize"), { note = "back" })
termo.keymap.set("mode-resize", "C-a", to_normal("mode-resize"), { note = "normal" })
mouse.apply("mode-resize")

-- Pistas por modo (las dibuja config.statusline): solo lo esencial, el resto
-- está en la ficha de ? (config.whichkey). Un tercer elemento es el modo al
-- que entra la tecla y se dibuja como pastilla de su color.
local hints = require("config.statusline").hints
hints.root = {
	{ { "M-hjkl", "foco" }, { "M-f", "flot" } },
	{ { "C-a", "NORMAL", "mode-normal" } },
}
hints.visual = {
	{ { "v", "selección" }, { "V", "línea" }, { "y", "copiar" }, { "/", "buscar" }, { "q", "salir" } },
	{ { "C-a", "NORMAL", "mode-normal" } },
}
hints.locked = {
	{ { "", "todo va al pane" } },
	{ { "C-M-a", "desbloquear" } },
}
hints["mode-normal"] = {
	{ { "hjkl", "foco" }, { "s v", "split" }, { "c", "cerrar" }, { "o", "zoom" }, { "gt", "tab" }, { "y", "copiar" }, { "p", "pegar" } },
	{ { "␣", "LEADER", "mode-leader" } },
	{ { "?", "ayuda" } },
}
hints["mode-leader"] = {
	{ { "s", "sesiones" }, { "f", "flot" }, { "e", "scratch" }, { "o", "archivos" }, { "/", "scrollback" }, { "p", "paleta" } },
	{ { "t", "TAB", "mode-tab" }, { "r", "RESIZE", "mode-resize" } },
	{ { "esc", "NORMAL", "mode-normal" } },
}
hints["mode-g"] = {
	{ { "t", "tab siguiente" }, { "T", "tab anterior" }, { "3t", "a la tab 3" } },
	{ { "esc", "NORMAL", "mode-normal" } },
}
hints["mode-reg"] = {
	{ { "a-z 0-9", "registro para el siguiente p, y o V" } },
	{ { "esc", "NORMAL", "mode-normal" } },
}
hints["mode-tab"] = {
	{ { "h l", "ir" }, { "H L", "mover" }, { "n", "nueva" }, { "x", "cerrar" }, { "r", "renombrar" } },
	{ { "esc", "NORMAL", "mode-normal" } },
	{ { "?", "ayuda" } },
}
hints["mode-resize"] = {
	{ { "hjkl", "5" }, { "HJKL", "1" }, { "=", "igualar" } },
	{ { "esc", "NORMAL", "mode-normal" } },
	{ { "?", "ayuda" } },
}
