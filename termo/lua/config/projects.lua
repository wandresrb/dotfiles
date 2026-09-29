-- Proyectos para el modo SESSION (config.sessions): las raíces donde buscar y
-- la lista de sesiones vivas, guardadas por resurrect y proyectos sin sesión.
--
--   require("config.projects").setup({ roots = { "~/repos" }, depth = 1 })
local api = termo.api
local M = {
	config = { roots = { "~/repos" }, depth = 1, hidden = { _floats = true } },
}

function M.setup(opts)
	for k, v in pairs(opts or {}) do
		M.config[k] = v
	end
end

local function expand(path)
	return (path:gsub("^~", os.getenv("HOME")))
end

-- Un nombre de sesión no puede llevar . ni : (tmux los usa en los targets).
local function session_name(dir)
	return (dir:match("([^/]+)/?$"):gsub("[.:]", "_"))
end

-- En vivo primero, luego guardadas por resurrect, luego proyectos; dentro de
-- cada grupo por nombre.
local rank_of = { live = 1, saved = 2, new = 3 }

local function collect(dirs)
	local live, saved, seen, items = {}, {}, {}, {}
	for _, s in ipairs(api.list_sessions()) do
		if not M.config.hidden[s.name] then
			live[s.name] = true
		end
	end
	for _, s in ipairs(termo.session.list()) do
		if not s.alive then
			saved[s.name] = true
		end
	end
	for _, dir in ipairs(dirs) do
		local name = session_name(dir)
		if not seen[name] then
			seen[name] = true
			local kind = live[name] and "live" or saved[name] and "saved" or "new"
			items[#items + 1] = { name = name, dir = dir, kind = kind }
		end
	end
	for name in pairs(live) do
		if not seen[name] then
			seen[name] = true
			items[#items + 1] = { name = name, kind = "live" }
		end
	end
	for name in pairs(saved) do
		if not seen[name] then
			items[#items + 1] = { name = name, kind = "saved" }
		end
	end
	table.sort(items, function(a, b)
		if rank_of[a.kind] ~= rank_of[b.kind] then
			return rank_of[a.kind] < rank_of[b.kind]
		end
		return a.name < b.name
	end)
	return items
end

-- find por cada raíz sin bloquear el servidor; cb(items) cuando terminan
-- todas. cb corre desde un callback de termo.system: ahí termo.cmd no tiene
-- cliente, así que quien llame debe nombrarlo con -c.
function M.scan(cb)
	local roots, dirs = M.config.roots, {}
	local pending = #roots
	if pending == 0 then
		return cb(collect(dirs))
	end
	for _, root in ipairs(roots) do
		termo.system({ "find", expand(root), "-mindepth", "1", "-maxdepth", tostring(M.config.depth),
		    "-type", "d", "-not", "-name", ".*" }, {
			on_stdout = function(line)
				dirs[#dirs + 1] = line
			end,
			on_exit = function()
				pending = pending - 1
				if pending == 0 then
					cb(collect(dirs))
				end
			end,
		})
	end
end

return M
