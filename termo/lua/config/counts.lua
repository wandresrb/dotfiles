-- Contadores de vim en NORMAL: 3j, 2w, 5+, 2gt. Los dígitos se acumulan por
-- cliente y la siguiente acción que cuenta los consume. Caducan a los 3 s, para
-- que un número suelto no se aplique a una tecla pulsada mucho después.
local util = require("config.util")
local M = {}

local state = util.state.counts or {}
util.state.counts = state

M.window = 3
M.max = 999

local function client()
	return termo.eval("#{client_name}")
end

local function live(c)
	local s = state[c]
	if s and os.time() - s.t <= M.window then
		return s
	end
	state[c] = nil
end

function M.push(digit)
	local c = client()
	local s = live(c)
	local n = digit
	if s then
		n = math.min(s.n * 10 + digit, M.max)
	elseif digit == 0 then
		return
	end
	state[c] = { n = n, t = os.time() }
	termo.cmd("refresh-client -S")
end

-- (n, dado): el contador pendiente, o 1 sin él; lo consume.
function M.take()
	local c = client()
	local s = live(c)
	state[c] = nil
	if s then
		return s.n, true
	end
	return 1, false
end

function M.clear()
	state[client()] = nil
end

-- Para la barra: el contador pendiente de un cliente, o nil.
function M.peek(c)
	local s = live(c)
	return s and s.n or nil
end

-- cmd repetido tantas veces como el contador (máximo 99).
function M.repeated(cmd)
	local n = math.min(M.take(), 99)
	local parts = {}
	for i = 1, n do
		parts[i] = cmd
	end
	return table.concat(parts, " ; ")
end

-- Una acción de NORMAL que se repite con el contador.
function M.counted(cmd)
	return function()
		termo.cmd(M.repeated(cmd))
	end
end

-- No se limpia al cambiar de tabla: tmux pasa un instante por root entre dos
-- teclas de un modo (ver util.to_normal), y eso borraría el contador antes de
-- la acción. Solo caduca.

return M
