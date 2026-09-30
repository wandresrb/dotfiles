-- Registros de vim con los buffers con nombre de termo: "a elige el registro a
-- para la siguiente acción. "ap pega de él; "ayp, "ayb y "aY copian la ruta, la
-- rama o la pantalla a él; "aV ... y copia la selección a él. Sin registro, todo
-- va al buffer de siempre.
local util = require("config.util")
local M = {}

local state = util.state.registers or {}
util.state.registers = state

local function client()
	return termo.eval("#{client_name}")
end

-- Buffer más reciente, para detectar si una selección creó uno nuevo.
local function top_buffer()
	local out = termo.api.cmd("list-buffers -F '#{buffer_name}'")
	return out and out:match("[^\n]+")
end

M.window = 5

-- Un registro sin usar caduca, como el contador: "a y cinco segundos después p
-- no debe pegar de a.
local function live(c)
	local s = state[c]
	if s and os.time() - s.t <= M.window then
		return s
	end
	state[c] = nil
end

function M.select(letter)
	local c = client()
	local s = { name = letter, t = os.time() }
	state[c] = s
	termo.cmd("refresh-client -S")
	-- Desde un temporizador termo.api.cmd devuelve la salida; ahí no hay
	-- cliente, por eso c se mide antes.
	termo.defer(1, function()
		s.top = top_buffer()
	end)
end

function M.peek(c)
	local s = live(c)
	return s and s.name or nil
end

-- El registro pendiente (consumiéndolo), o nil.
function M.take()
	local c = client()
	local s = live(c)
	state[c] = nil
	return s and s.name or nil
end

-- Como take, pero se queda a la espera de que termine VISUAL: la selección se
-- copia después, al salir de copy mode.
function M.hold(c)
	local s = live(c)
	if s then
		state[c] = nil
		state.visual = { name = s.name, top = s.top, client = c }
	end
end

-- Al salir de VISUAL, si la selección creó un buffer nuevo, se llama como el
-- registro pedido.
function M.finish()
	local held = state.visual
	state.visual = nil
	if held == nil then
		return
	end
	termo.defer(40, function()
		local top = top_buffer()
		if top and top ~= held.top then
			termo.api.cmd("delete-buffer -b " .. held.name)
			termo.api.cmd("set-buffer -n " .. held.name)
		end
	end)
end

return M
