-- :comandos de NORMAL (:) para lo que no merece tecla. Con desc cada uno sale
-- también en la paleta.
local util = require("config.util")
local here, quote = util.here, util.quote

-- bare: qué hacer sin subcomando (nil = error con el uso).
local function subcommands(name, subs, usage, desc, bare)
	termo.command.define(name, function(args)
		if #args == 0 and bare then
			return bare()
		end
		local sub = subs[args[1]]
		if sub == nil then
			error(name .. ": " .. usage, 0)
		end
		sub(args[2])
	end, { nargs = bare and "*" or "+", desc = desc })
end

local function message(prefix)
	return function(err, what)
		termo.ui.message("%s: %s", prefix, err or tostring(what or "ok"))
	end
end

subcommands("session", {
	open = function(name)
		if not util.session_exists(name) then
			termo.cmd("new-session -d -s " .. quote(name) .. here)
		end
		termo.cmd("switch-client -t " .. quote("=" .. name))
	end,
	new = function(name)
		termo.cmd("new-session -d -s " .. quote(name) .. here)
		termo.cmd("switch-client -t " .. quote("=" .. name))
	end,
	kill = function(name)
		termo.cmd("kill-session" .. (name and " -t " .. quote("=" .. name) or ""))
	end,
	rename = function(name)
		termo.cmd("rename-session -- " .. quote(name))
	end,
	list = function()
		termo.cmd("choose-tree -s")
	end,
	-- Las que resurrect tiene guardadas y no están vivas, para revivirlas.
	saved = function()
		termo.session.menu()
	end,
	clean = function()
		local removed = termo.session.clean()
		termo.ui.message("session: olvidadas %d guardadas", #removed)
	end,
	del = function(name)
		termo.ui.message(termo.session.del(name) and "session: borrada" or "session: no estaba guardada")
	end,
}, "open|new|kill|rename|list|saved|clean|del [nombre]", "Sesiones: modo SESSION (:session)", function()
	require("config.sessions").open()
end)

subcommands("layout", {
	save = function(name)
		termo.layout.save(name, nil, { done = message("layout guardado") })
	end,
	load = function(name)
		local spec, err = termo.layout.load(name)
		if spec == nil then
			error("layout: " .. tostring(err), 0)
		end
		termo.layout.apply(spec, { done = message("layout " .. name) })
	end,
	list = function()
		termo.layout.list(function(names)
			if #names == 0 then
				return termo.ui.message("layout: ninguno guardado (:layout save nombre)")
			end
			local items = {}
			for i, name in ipairs(names) do
				items[#items + 1] = { name, i <= 9 and tostring(i) or "", function()
					local spec = termo.layout.load(name)
					if spec then
						termo.layout.apply(spec, { done = message("layout " .. name) })
					end
				end }
			end
			termo.ui.menu({ title = "Layouts", items = items })
		end)
	end,
	swap = function()
		require("config.extras").layout_swap()
	end,
}, "save|load|list|swap [nombre]", "Layouts (:layout save|load|list|swap)")

termo.command.define("float", function(args)
	termo.float.new({ cmd = #args > 0 and table.concat(args, " ") or nil })
end, { nargs = "*", desc = "Pane flotante (:float [cmd])" })

-- :pop y no :popup, que es el alias de display-popup en tmux.
termo.command.define("pop", function(args)
	require("config.extras").popup(#args > 0 and table.concat(args, " ") or nil)
end, { nargs = "*", desc = "Popup (:pop [cmd])" })

-- :locked y no :lock, que es el alias de lock-server en tmux.
termo.command.define("locked", function()
	require("config.extras").lock()
end, { nargs = 0, desc = "Bloquear: todo pasa al termo anidado (:locked)" })

termo.command.define("unlocked", function()
	require("config.extras").unlock()
end, { nargs = 0 })

-- Nombres de vim para lo que ya existe. Los define termo.command, que rechaza
-- los nombres que ya son un comando o el prefijo único de uno.
termo.command.define("vs", function()
	termo.cmd("split-window -h" .. here)
end, { nargs = 0, desc = "Split a la derecha (:vs)" })

termo.command.define("q", function()
	termo.cmd("kill-pane")
end, { nargs = 0, desc = "Cerrar el pane (:q)" })

-- Ctrl-w o cierra los demás; aquí es zoom, que se deshace.
termo.command.define("only", function()
	termo.cmd("resize-pane -Z")
end, { nargs = 0, desc = "Zoom del pane (:only)" })

termo.command.define("tabnew", function()
	termo.cmd("new-window" .. here)
end, { nargs = 0, desc = "Tab nueva (:tabnew)" })

termo.command.define("tabclose", function()
	termo.cmd("kill-window")
end, { nargs = 0, desc = "Cerrar la tab (:tabclose)" })

termo.command.define("tabmove", function(args)
	local n = tonumber(args[1])
	if n == nil then
		error("tabmove: tabmove N", 0)
	end
	termo.cmd("move-window -t :" .. math.floor(n))
end, { nargs = 1, desc = "Mover la tab a la posición N (:tabmove N)" })

termo.command.define("colorscheme", function(args)
	local theme = require("config.theme")
	if #args == 0 then
		return theme.menu()
	end
	theme.set(args[1])
end, { nargs = "?", desc = "Tema (:colorscheme [nombre], como :theme)" })

-- :b nombre: las sesiones son los buffers. Viva → cambia; guardada → la revive.
termo.command.define("b", function(args)
	local name = args[1]
	if name == nil then
		error("b: b sesión", 0)
	end
	if not util.session_exists(name) then
		local ok, err = termo.session.revive(name)
		if not ok then
			error("b: no hay sesión " .. name .. " (" .. tostring(err) .. ")", 0)
		end
	end
	termo.cmd("switch-client -t " .. quote("=" .. name))
end, { nargs = 1, desc = "Ir a la sesión (:b nombre)" })

termo.command.define("help", function(args)
	require("config.help").open(args[1])
end, { nargs = "?", desc = "Ayuda (:help [tema])" })

termo.command.define("checkhealth", function()
	require("config.health").open()
end, { nargs = 0, desc = "Qué herramientas hay y qué falta (:checkhealth)" })

-- sp es el prefijo único de split-window y termo.command lo rechaza: va como
-- alias directo. Índice fijo para que recargar no lo duplique.
termo.cmd("set -s 'command-alias[100]' " .. quote("sp=split-window -v" .. here))
