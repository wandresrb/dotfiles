-- Los pickers de fzf (config.pick), al estilo de telescope: archivos, carpetas,
-- scrollback, URLs, panes y flotantes, copias. Cada uno cuelga del líder
-- (config.modes). Los que necesitan preguntarle algo a termo desde el popup
-- lo hacen con `termo -S <socket>`.
local util = require("config.util")
local pick = require("config.pick")
local quote = util.quote
local M = {}

local function send_text(pane, text)
	termo.cmd("send-keys -t " .. pane .. " -l -- " .. quote(text))
end

local function copy(text, what)
	termo.cmd("set-buffer -w -- " .. quote(text))
	termo.ui.message("%s copiado", what)
end

local function absolute(path, cwd)
	if path:sub(1, 1) == "~" then
		return os.getenv("HOME") .. path:sub(2)
	elseif path:sub(1, 1) == "/" then
		return path
	end
	return cwd .. "/" .. path
end

local function exists(path)
	local f = io.open(path)
	if f then
		f:close()
		return true
	end
	return false
end

-- Abrir un archivo: en el nvim del pane si es lo que corre, y si no en un
-- split nuevo con el editor.
local function open_file(path, pane, cwd, command)
	if command == "nvim" or command == "vim" then
		local arg = path:gsub("[ %%#|\\]", "\\%0")
		termo.cmd("send-keys -t " .. pane .. " Escape ; send-keys -t " .. pane .. " -l -- " ..
		    quote(":edit " .. arg) .. " ; send-keys -t " .. pane .. " Enter")
	else
		termo.cmd("split-window -h -c " .. quote(cwd) .. " " .. quote("nvim " .. quote(path)))
	end
end

-- Archivos del proyecto (respeta .gitignore), con vista previa.
function M.files()
	local pane = termo.eval("#{pane_id}")
	local cwd = termo.eval("#{pane_current_path}")
	local command = termo.eval("#{pane_current_command}")
	pick.run({
		title = "archivos",
		prompt = "archivo> ",
		source = "fd --type f --hidden --exclude .git --color never",
		preview = "bat --color=always --style=numbers --line-range=:300 {}",
		header = "Enter abrir · C-s split · C-p pegar ruta · C-y copiar ruta",
		expect = { "ctrl-s", "ctrl-p", "ctrl-y" },
		on_choice = function(key, line)
			local path = absolute(line, cwd)
			if key == "ctrl-p" then
				send_text(pane, line)
			elseif key == "ctrl-y" then
				copy(path, "ruta")
			elseif key == "ctrl-s" then
				termo.cmd("split-window -h -c " .. quote(cwd) .. " " .. quote("nvim " .. quote(path)))
			else
				open_file(path, pane, cwd, command)
			end
		end,
	})
end

-- Ir a una sesión con ese nombre: la viva, la guardada (se revive) o una nueva
-- en la carpeta.
local function goto_session(name, dir)
	if not util.session_exists(name) then
		local saved = false
		for _, s in ipairs(termo.session.list()) do
			if s.name == name and not s.alive then
				saved = true
			end
		end
		if saved then
			local ok, err = termo.session.revive(name)
			if not ok then
				return termo.ui.message("sesión: %s", tostring(err))
			end
		else
			termo.cmd("new-session -d -s " .. quote(name) .. " -c " .. quote(dir))
		end
	end
	termo.cmd("switch-client -t " .. quote("=" .. name) .. " ; switch-client -T root")
end

-- Carpetas: las más usadas (zoxide) y las de ~/repos, para ir a una sesión.
function M.dirs()
	pick.run({
		title = "carpetas",
		prompt = "carpeta> ",
		source = [[{ zoxide query -l 2>/dev/null; fd --type d --max-depth 2 --color never . "$HOME/repos" 2>/dev/null; } ]] ..
		    [[| sed 's:/$::' | awk '!seen[$0]++']],
		preview = "ls -1A --color=always {}",
		header = "Enter sesión ahí · C-t tab nueva ahí",
		expect = { "ctrl-t" },
		on_choice = function(key, dir)
			if key == "ctrl-t" then
				return termo.cmd("new-window -c " .. quote(dir))
			end
			goto_session((dir:match("([^/]+)/?$") or dir):gsub("[.:]", "_"), dir)
		end,
	})
end

-- Buscar en el scrollback del pane; al elegir, copy mode salta a esa línea (la
-- más reciente si se repite).
function M.scrollback()
	local pane = termo.eval("#{pane_id}")
	local client = termo.eval("#{client_name}")
	pick.run({
		title = "scrollback",
		prompt = "línea> ",
		source = pick.termo() .. " capture-pane -p -J -S - -t " .. pane .. " | tac | awk 'NF && !seen[$0]++'",
		header = "Enter saltar (copy mode) · C-y copiar la línea",
		expect = { "ctrl-y" },
		args = { "--tiebreak=index" },
		on_choice = function(key, line)
			if key == "ctrl-y" then
				return copy(line, "línea")
			end
			termo.cmd("set -g @visual_from " .. quote(client) .. " ; switch-client -T root ; copy-mode -t " .. pane ..
			    " ; send-keys -X -t " .. pane .. " search-backward-text " .. quote(line))
		end,
	})
end

local FIND = [==[
CAP=$(@TERMO@ capture-pane -p -J -S - -t @PANE@)
URL='(https?|ftp|ssh|git|file)://[^[:space:]<>"'"'"'()]+'
NOURL=$(sed -E "s#$URL##g" <<<"$CAP")
{
grep -oE "$URL" <<<"$CAP" | sed 's/[.,;:]$//; s/^/url\t/'
grep -oE '(~|\.{1,2})?/[[:alnum:]_.@+-]+(/[[:alnum:]_.@+-]+)+' <<<"$NOURL" | sed 's/[.,;:]$//; s/^/ruta\t/'
grep -oE '\b[0-9a-f]{7,40}\b' <<<"$NOURL" | sed 's/^/hash\t/'
} | tac | awk '!seen[$0]++'
]==]

-- URLs, rutas y hashes que se ven en el pane (como tmux-fzf-url).
function M.find()
	local pane = termo.eval("#{pane_id}")
	local cwd = termo.eval("#{pane_current_path}")
	local command = termo.eval("#{pane_current_command}")
	pick.run({
		title = "urls, rutas y hashes",
		prompt = "> ",
		source = (FIND:gsub("@TERMO@", (pick.termo():gsub("%%", "%%%%"))):gsub("@PANE@", (pane:gsub("%%", "%%%%")))),
		header = "Enter abrir/copiar · C-p pegar · C-y copiar",
		delimiter = "\t",
		expect = { "ctrl-p", "ctrl-y" },
		on_choice = function(key, line)
			local kind, value = line:match("^(%w+)\t(.*)$")
			if kind == nil then
				return
			end
			if key == "ctrl-p" then
				return send_text(pane, value)
			elseif key == "ctrl-y" then
				return copy(value, kind)
			end
			if kind == "url" then
				termo.system({ "xdg-open", value }, {})
			elseif kind == "ruta" and exists(absolute(value, cwd)) then
				open_file(absolute(value, cwd), pane, cwd, command)
			else
				copy(value, kind)
			end
		end,
	})
end

-- Todos los panes de todas las sesiones, con los flotantes (visibles y ocultos
-- en _floats) primero. Al elegir se va allí; un flotante oculto vuelve.
function M.panes()
	local t = pick.termo()
	local format = [["#{pane_id}"$'\t'"#{?#{==:#{session_name},_floats},oculto,#{?pane_floating_flag,flotante,pane}}  ]] ..
	    [[#{session_name}:#{window_index}.#{pane_index}  #{pane_current_command}  #{pane_title}  #{b:pane_current_path}"]]
	pick.run({
		title = "panes y flotantes",
		prompt = "pane> ",
		source = t .. " list-panes -a -F " .. format .. [[ | grep -v 'oculto  _floats:1.1  tail' ]] ..
		    [[| sort -s -t$'\t' -k2,2]],
		preview = t .. " capture-pane -p -e -t {1}",
		delimiter = "\t",
		with_nth = "2..",
		header = "Enter ir (o traer el flotante oculto)",
		on_choice = function(_, line)
			local id, label = line:match("^(%%%d+)\t(%S+)")
			if id == nil then
				return
			end
			if label == "oculto" then
				require("config.floats").reveal(id)
			end
			termo.cmd("switch-client -t " .. id .. " ; switch-client -T root")
			if label ~= "pane" then
				termo.cmd("move-pane -P front -s " .. id)
			end
		end,
	})
end

-- Historial de copias: los buffers de termo, con vista previa.
function M.buffers()
	local t = pick.termo()
	local pane = termo.eval("#{pane_id}")
	pick.run({
		title = "historial de copias",
		prompt = "buffer> ",
		source = t .. [[ list-buffers -F "#{buffer_name}"$'\t'"#{buffer_size}B  #{buffer_sample}"]],
		preview = t .. " show-buffer -b {1}",
		delimiter = "\t",
		with_nth = "2..",
		header = "Enter pegar · C-d borrar",
		expect = { "ctrl-d" },
		on_choice = function(key, line)
			local name = line:match("^([^\t]+)")
			if key == "ctrl-d" then
				return termo.cmd("delete-buffer -b " .. quote(name))
			end
			termo.cmd("paste-buffer -p -b " .. quote(name) .. " -t " .. pane)
		end,
	})
end

return M
