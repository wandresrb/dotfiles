-- fzf en un popup, como los pickers de telescope o fzf-lua en nvim. Para listas
-- pequeñas (sesiones, paleta) sirve la barra; para las grandes, o con vista
-- previa, esto. Sin fzf avisa y no hace nada.
--
--   require("config.pick").run{
--     title = "archivos",
--     source = "fd --type f",          -- comando de shell que da las líneas
--     preview = "bat --color=always {}",
--     expect = { "ctrl-y" },           -- teclas extra además de Enter
--     delimiter = "\t", with_nth = "2..",
--     on_choice = function(key, line) end,  -- key "" es Enter
--   }
--
-- source corre en el directorio del pane. termo(), el nombre del binario con
-- el socket de este servidor, sirve para lo que hay que preguntarle a termo
-- desde source o preview.
local util = require("config.util")
local M = {}

-- fzf lee de source por una tubería y escribe la elección en un archivo: el
-- popup se queda el teclado y on_close lee el archivo al cerrarse.
local SCRIPT = [==[
out=$1; src=$2; shift 2
bash -c "$src" | fzf "$@" > "$out"
]==]

local function which(name)
	for dir in (os.getenv("PATH") or ""):gmatch("[^:]+") do
		local f = io.open(dir .. "/" .. name)
		if f then
			f:close()
			return true
		end
	end
	return false
end
M.which = which

-- El comando para llamar a este servidor desde un script del popup.
function M.termo()
	return "termo -S " .. util.quote(termo.eval("#{socket_path}"))
end

local function colors(p)
	return table.concat({
		"fg:" .. p.fg, "bg:" .. p.bg, "hl:" .. p.accent, "fg+:" .. p.fg, "bg+:" .. p.surface,
		"hl+:" .. p.accent, "info:" .. p.muted, "prompt:" .. p.accent, "pointer:" .. p.accent,
		"marker:" .. p.green, "header:" .. p.muted, "border:" .. p.surface,
	}, ",")
end

function M.run(spec)
	if not which("fzf") then
		return termo.ui.message("fzf no está instalado (:checkhealth)")
	end
	local client = termo.eval("#{client_name}")
	local cols = tonumber(termo.eval("#{client_width}")) or 80
	local rows = tonumber(termo.eval("#{client_height}")) or 24
	local cwd = termo.eval("#{pane_current_path}")
	local p = util.state.palette or require("themes.kanagawa")

	local source = spec.source
	local list_file
	if spec.items then
		list_file = os.tmpname()
		local f = io.open(list_file, "w")
		if f == nil then
			return
		end
		f:write(table.concat(spec.items, "\n"), "\n")
		f:close()
		source = "cat " .. util.quote(list_file)
	end
	local out = os.tmpname()
	os.remove(out)

	local args = { "--ansi", "--layout=reverse", "--border=none", "--prompt=" .. (spec.prompt or "> "),
	    "--color=" .. colors(p), "--info=inline-right", "--bind=ctrl-/:toggle-preview" }
	if spec.header then
		args[#args + 1] = "--header=" .. spec.header
	end
	if spec.delimiter then
		args[#args + 1] = "--delimiter=" .. spec.delimiter
	end
	if spec.with_nth then
		args[#args + 1] = "--with-nth=" .. spec.with_nth
	end
	if spec.expect and #spec.expect > 0 then
		args[#args + 1] = "--expect=" .. table.concat(spec.expect, ",")
	end
	if spec.preview then
		args[#args + 1] = "--preview=" .. spec.preview
		args[#args + 1] = "--preview-window=" .. (cols >= 110 and "right,55%,border-left" or "down,40%,border-top")
	end
	for _, a in ipairs(spec.args or {}) do
		args[#args + 1] = a
	end

	local cmd = { "bash", "-c", SCRIPT, "pick", out, source }
	for _, a in ipairs(args) do
		cmd[#cmd + 1] = a
	end
	termo.ui.popup({
		cmd = cmd,
		cwd = cwd,
		w = cols - 4,
		h = rows - 4,
		x = 2,
		y = 1,
		title = " " .. (spec.title or "buscar") .. "  (Enter elige · Esc cierra)" .. " ",
		client = client,
		on_close = function()
			local lines = {}
			local r = io.open(out)
			if r then
				for line in r:lines() do
					lines[#lines + 1] = line
				end
				r:close()
			end
			os.remove(out)
			if list_file then
				os.remove(list_file)
			end
			local key, choice
			if spec.expect and #spec.expect > 0 then
				key, choice = lines[1] or "", lines[2]
			else
				key, choice = "", lines[1]
			end
			if choice == nil or choice == "" then
				return
			end
			spec.on_choice(key, choice)
		end,
	})
end

return M
