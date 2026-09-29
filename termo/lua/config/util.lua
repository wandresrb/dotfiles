-- Lo que comparten los módulos de config.
local api = termo.api
local M = {}

M.here = " -c '#{pane_current_path}'"

-- Iconos de Nerd Font (v3), todos de una columna en la zona de uso privado.
-- Van como escapes: el carácter literal se pierde con facilidad al copiarlo.
M.icons = {
	session = "\u{F489}", -- nf-oct-terminal
	branch = "\u{E725}", -- nf-dev-git_branch
	folder = "\u{F07B}", -- nf-fa-folder
	clock = "\u{F017}", -- nf-fa-clock_o
	live = "\u{F111}", -- nf-fa-circle
	saved = "\u{F0C7}", -- nf-fa-floppy_o
	project = "\u{F07C}", -- nf-fa-folder_open
	enter = "\u{F105}", -- nf-fa-angle_right: la tecla entra a otro modo
	back = "\u{F0E2}", -- nf-fa-undo: a dónde vuelve C-a
	float = "\u{F2D2}", -- nf-fa-window_restore: flotantes ocultos
}
M.config_dir = os.getenv("HOME") .. "/.config/termo"
M.init = M.config_dir .. "/init.lua"

-- Estado que sobrevive a una recarga con run-lua -f. init.lua vacía
-- package.loaded de config.* para releer los módulos, pero no esta clave.
M.state = package.loaded["dotfiles.termo"] or {}
package.loaded["dotfiles.termo"] = M.state

-- termo.on con registro: reset() los quita todos al recargar, si no cada
-- recarga añade otro handler y el mismo evento corre N veces.
function M.on(event, fn)
	local ids = M.state.handlers or {}
	M.state.handlers = ids
	ids[#ids + 1] = termo.on(event, fn)
end

function M.reset()
	for _, id in ipairs(M.state.handlers or {}) do
		termo.off(id)
	end
	M.state.handlers = {}
	-- La paleta no deduplica: sin esto cada recarga repite todas sus
	-- entradas. palette.setup y los módulos las vuelven a añadir.
	local entries = termo.palette.entries
	for i = #entries, 1, -1 do
		entries[i] = nil
	end
	-- Nombres de versiones anteriores de este init.lua, para que la primera
	-- recarga sobre un servidor viejo no deje handlers colgados.
	for _, id in ipairs(M.state.on_ids or {}) do
		termo.off(id)
	end
	M.state.on_ids = nil
	if M.state.on_mode then
		termo.off(M.state.on_mode)
		M.state.on_mode = nil
	end
end

function M.quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

function M.session_id(name)
	for _, s in ipairs(api.list_sessions()) do
		if s.name == name then
			return s.id
		end
	end
end

function M.session_exists(name)
	return M.session_id(name) ~= nil
end

-- Entrar a NORMAL desde un modo reescribe el C-a de NORMAL para volver a él:
-- así C-a alterna entre NORMAL y el último modo. Va en el propio binding y no
-- en client-key-table-changed porque al pulsar una tecla de un modo tmux pasa
-- un instante por root, y el evento vería root en vez de TAB o RESIZE.
-- Los run-lua arman la ficha de config.whichkey, al entrar a NORMAL y al
-- volver con C-a a TAB, RESIZE o SESSION. @normal_back es a dónde vuelve C-a,
-- para enseñarlo en la barra.
function M.to_normal(from)
	local back = "switch-client -T " .. from
	if from ~= "root" then
		back = back .. " ; " .. M.arm(from)
	end
	return "bind -N back -T mode-normal C-a { " .. back .. " } ; set -g @normal_back " .. from ..
	    " ; switch-client -T mode-normal ; " .. M.arm("mode-normal")
end

-- Tras entrar a key_table: la ficha de ayuda sale si no se pulsa nada.
function M.arm(key_table)
	return "run-lua \"require('config.whichkey').arm('" .. key_table .. "')\""
end

-- popup de termo solo acepta columnas y líneas, no porcentajes.
function M.client_size(fraction)
	local w = tonumber(api.eval("#{client_width}")) or 80
	local h = tonumber(api.eval("#{client_height}")) or 24
	return math.floor(w * fraction), math.floor(h * fraction)
end

return M
