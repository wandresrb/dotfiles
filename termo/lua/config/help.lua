-- :help como el de nvim: una página por concepto en doc/ (texto que editas tú),
-- que se abre en un popup con less. :help sin tema lista los temas; :help tema
-- abre la página (basta un prefijo si es único).
local util = require("config.util")
local pick = require("config.pick")
local M = {}

M.dir = util.config_dir .. "/doc"

local function read(path)
	local f = io.open(path)
	if f == nil then
		return nil
	end
	local text = f:read("*a")
	f:close()
	return text
end

-- Los temas salen de index.txt: "tema  descripción" por línea.
function M.topics()
	local topics = {}
	local text = read(M.dir .. "/index.txt")
	for line in (text or ""):gmatch("[^\n]+") do
		local name, desc = line:match("^(%S+)%s+(.+)$")
		if name and read(M.dir .. "/" .. name .. ".txt") then
			topics[#topics + 1] = { name = name, desc = desc }
		end
	end
	return topics
end

-- ctx = { client, w, h } medido al pulsar la tecla: show también se llama desde
-- el cierre del picker, y ahí no se puede abrir otro popup (el cierre de un
-- popup corre dentro de su liberación) ni medir el cliente. Se difiere.
local function show(name, ctx)
	local function open()
		termo.ui.popup({
			cmd = { "less", "-R", "-~", M.dir .. "/" .. name .. ".txt" },
			w = math.max(ctx.w, 60),
			h = math.max(ctx.h, 12),
			title = " help: " .. name .. " · j k desplazan · / busca · q cierra ",
			client = ctx.client,
		})
	end
	if ctx.deferred then
		termo.defer(30, open)
	else
		open()
	end
end

function M.open(topic)
	local w, h = util.client_size(0.85)
	local ctx = { client = termo.eval("#{client_name}"), w = w, h = h }
	local topics = M.topics()
	if #topics == 0 then
		return termo.ui.message("help: no hay páginas en %s", M.dir)
	end
	if topic ~= nil and topic ~= "" then
		local hits = {}
		for _, t in ipairs(topics) do
			if t.name == topic then
				return show(t.name, ctx)
			elseif t.name:sub(1, #topic) == topic then
				hits[#hits + 1] = t.name
			end
		end
		if #hits == 1 then
			return show(hits[1], ctx)
		end
		return termo.ui.message("help: %s (temas: %s)", #hits == 0 and "no hay ese tema" or "tema ambiguo",
		    table.concat(#hits == 0 and (function()
			local names = {}
			for _, t in ipairs(topics) do
				names[#names + 1] = t.name
			end
			return names
		end)() or hits, ", "))
	end
	if pick.which("fzf") then
		local items = {}
		for _, t in ipairs(topics) do
			items[#items + 1] = ("%-12s\t%s"):format(t.name, t.desc)
		end
		return pick.run({
			title = "help",
			prompt = "tema> ",
			items = items,
			delimiter = "\t",
			preview = "bat --color=always --style=plain --language=help " .. util.quote(M.dir) ..
			    "/$(echo {1} | tr -d ' ').txt 2>/dev/null || cat " .. util.quote(M.dir) .. "/$(echo {1} | tr -d ' ').txt",
			on_choice = function(_, line)
				ctx.deferred = true
				show((line:match("^(%S+)")), ctx)
			end,
		})
	end
	local menu = {}
	for i, t in ipairs(topics) do
		menu[#menu + 1] = { t.name .. "  " .. t.desc, i <= 9 and tostring(i) or "", function()
			ctx.deferred = true
			show(t.name, ctx)
		end }
	end
	termo.ui.menu({ title = "help", items = menu })
end

return M
