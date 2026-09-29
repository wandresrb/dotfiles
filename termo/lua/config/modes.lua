-- Modos a lo vim. INSERT es la tabla root: todo va al pane y solo Ctrl-a sale
-- de ahí. Es el locked de Zellij hecho modo por defecto, para que Escape y los
-- Ctrl de nvim no se pierdan nunca. NORMAL es donde se maneja el multiplexor.
--
-- Sin prefijo: si C-a fuera el prefijo, tmux lo miraría antes que la tabla
-- root y nunca llegaría al binding que entra en NORMAL. La tabla prefix de
-- tmux sigue a mano con \ desde NORMAL.
local util = require("config.util")
local here, to_normal = util.here, util.to_normal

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

-- once: la acción no vuelve a NORMAL por su cuenta (sale a INSERT o a otro
-- modo), así que su rhs dice a dónde va.
termo.mode.define("normal", {
	keys = {
		h = { "select-pane -L", "←" },
		j = { "select-pane -D", "↓" },
		k = { "select-pane -U", "↑" },
		l = { "select-pane -R", "→" },
		s = { "split-window -v" .. here, "split" },
		v = { "split-window -h" .. here, "vsplit" },
		o = { "split-window -v" .. here .. " ; switch-client -T root", "split+insert", once = true },
		O = { "split-window -h" .. here .. " ; switch-client -T root", "vsplit+insert", once = true },
		x = { "kill-pane", "close" },
		z = { "resize-pane -Z", "zoom" },
		-- F: el pane actual pasa a flotante, o vuelve al layout si ya lo era.
		F = { "if -F '#{pane_floating_flag}' { join-pane -h -t '{top-left}' } { break-pane -W }", "float pane" },
		-- f: mostrar/ocultar los flotantes, como Ctrl-p w en Zellij; vuelve a
		-- INSERT para escribir en el flotante.
		f = { function()
			require("config.floats").toggle()
			termo.cmd("switch-client -T root")
		end, "floats", once = true },
		a = { "stack-pane", "stack" },
		A = { "stack-pane -n", "stack next" },
		["="] = { "select-layout -E", "equalize" },
		L = { call("config.extras", "layout_swap"), "layout" },
		t = { "switch-client -T mode-tab ; " .. util.arm("mode-tab"), "tab…", once = true },
		r = { "switch-client -T mode-resize ; " .. util.arm("mode-resize"), "resize…", once = true },
		["?"] = { function()
			require("config.whichkey").show("mode-normal")
		end, "help" },
		-- Copy mode ya es vi; se sale de NORMAL porque en una tabla de modo
		-- las teclas no llegarían a copy-mode-vi. @visual_from dice a qué
		-- cliente devolver a NORMAL cuando termine (config.yank).
		V = { "set -gF @visual_from '#{client_name}' ; switch-client -T root ; copy-mode", "visual", once = true },
		p = { "paste-buffer -p ; switch-client -T root", "paste", once = true },
		-- choose-buffer es un modo del pane: sus teclas solo llegan desde root.
		P = { "switch-client -T root ; choose-buffer -Z", "buffers", once = true },
		S = { call("config.sessions", "open"), "sessions" },
		Space = { function()
			termo.palette.open()
		end, "palette" },
		e = { call("config.extras", "scratch"), "scratch" },
		m = { call("config.extras", "pane_menu"), "menu" },
		-- -b: sin él command-prompt espera al Enter y la vuelta a NORMAL que
		-- añade el modo corre después del comando, pisando a los que cambian
		-- de modo (:locked, :project). Así la vuelta ocurre al abrir el prompt,
		-- que se queda las teclas, y al terminar sigues en NORMAL como en vim.
		[":"] = { "command-prompt -b", "cmd" },
		["\\"] = { "switch-client -T prefix", "tmux", once = true },
		R = { "run-lua -f '" .. util.init .. "'", "reload" },
		i = { "switch-client -T root", "insert", once = true },
		-- C-a en NORMAL vuelve al último modo; lo reescribe to_normal() al
		-- entrar. root con el pane en copy mode es VISUAL.
		["C-a"] = { "switch-client -T root", "back", once = true },
	},
})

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
	{ { "s v", "split" }, { "x", "cerrar" }, { "f", "flot" }, { "p", "pegar" }, { "␣", "paleta" } },
	{ { "t", "TAB", "mode-tab" }, { "r", "RESIZE", "mode-resize" }, { "S", "SESSION", "mode-session" } },
	{ { "?", "ayuda" } },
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
