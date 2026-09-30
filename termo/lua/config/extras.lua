-- Lo que trae termo y se activa aquí: paleta, layouts guardados, popups,
-- menú del pane y un LOCKED para un termo anidado. Las teclas están en
-- config.modes y los :comandos en config.commands.
local util = require("config.util")
local state = util.state
local here = util.here
local M = {}

-- Paleta: Space en NORMAL. Trae todos los comandos de tmux y, además, las
-- acciones propias con su tecla, para encontrar lo que no cabe en la barra.
termo.palette.setup({})
local keys = {
	{ "Split abajo  (s)", "split-window -v" .. here },
	{ "Split a la derecha  (v)", "split-window -h" .. here },
	{ "Split abajo y escribir", "split-window -v" .. here .. " ; switch-client -T root" },
	{ "Split a la derecha y escribir", "split-window -h" .. here .. " ; switch-client -T root" },
	{ "Apilar pane  (Space a)", "stack-pane" },
	{ "Siguiente en la pila  (Space A)", "stack-pane -n" },
	{ "Igualar panes  (=)", "select-layout -E" },
	{ "Zoom  (o)", "resize-pane -Z" },
	{ "Flotantes: mostrar/ocultar  (Space f)", function()
		require("config.floats").toggle()
	end },
	{ "Pane flotante/en el layout  (Space F)", "if -F '#{pane_floating_flag}' { join-pane -h -t '{top-left}' } { break-pane -W }" },
	{ "Rotar layouts guardados  (Space l)", function()
		M.layout_swap()
	end },
	{ "Terminal scratch en popup  (Space e)", function()
		M.scratch()
	end },
	{ "Menú del pane  (Space m)", function()
		M.pane_menu()
	end },
	{ "Buscar archivos  (Space o)", function()
		require("config.pickers").files()
	end },
	{ "Buscar carpetas  (Space z)", function()
		require("config.pickers").dirs()
	end },
	{ "Buscar en el scrollback  (Space /)", function()
		require("config.pickers").scrollback()
	end },
	{ "URLs, rutas y hashes del pane  (Space u)", function()
		require("config.pickers").find()
	end },
	{ "Panes y flotantes  (Space b)", function()
		require("config.pickers").panes()
	end },
	{ "Historial de copias  (Space y)", function()
		require("config.pickers").buffers()
	end },
	{ "Otro flotante  (Space n)", function()
		require("config.floats").new()
	end },
	{ "Ayuda: temas  (Space H)", function()
		require("config.help").open()
	end },
	{ "Health: qué herramientas hay  (:checkhealth)", function()
		require("config.health").open()
	end },
	{ "Tabla prefix de tmux  (\\)", "switch-client -T prefix" },
	{ "Recargar init.lua  (Space R)", "run-lua -f '" .. util.init .. "'" },
	-- termo.session la añade al arrancar, pero util.reset() vacía la paleta.
	{ "Sesiones guardadas: revivir  (:session saved)", function()
		termo.session.menu()
	end },
}
for _, k in ipairs(keys) do
	termo.palette.add(k[1], k[2])
end

-- Layouts guardados en ~/.config/termo/layouts, o sea en dotfiles.
function M.layout_swap()
	termo.layout.swap({ done = function(err, name)
		termo.ui.message(err and ("layout: " .. err) or ("layout: " .. name))
	end })
end

-- popup se cierra al salir del comando; un flotante (f) sigue vivo.
function M.popup(cmd)
	local w, h = util.client_size(0.8)
	termo.ui.popup({
		cmd = cmd,
		w = w,
		h = h,
		cwd = termo.eval("#{pane_current_path}"),
		title = cmd and (" " .. cmd .. " · se cierra al salir ") or " scratch · se borra al salir · Ctrl-d cierra ",
	})
end

function M.scratch()
	M.popup(nil)
end

function M.pane_menu()
	termo.ui.menu({
		title = "Pane",
		items = {
			{ "Split abajo", "s", "split-window -v" .. here },
			{ "Split a la derecha", "v", "split-window -h" .. here },
			{ "Flotante / al layout", "f", "if -F '#{pane_floating_flag}' { join-pane -h -t '{top-left}' } { break-pane -W }" },
			{ "Apilar", "a", "stack-pane" },
			{ "Zoom", "z", "resize-pane -Z" },
			{ "Renombrar", "r", [[command-prompt -I '#{pane_title}' 'select-pane -T "%%"']] },
			{},
			{ "Cerrar", "x", function()
				termo.ui.confirm("¿Cerrar el pane?", function(yes)
					if yes then
						termo.cmd("kill-pane")
					end
				end)
			end },
		},
	})
end

-- LOCKED: para un termo dentro de otro (SSH). C-a deja de entrar en NORMAL y
-- se reenvía al pane, así llega al termo de dentro; C-M-a desbloquea. Propio
-- y no termo.mode.lock, que solo pone el prefijo en None y nuestro C-a es un
-- binding de root.
M.unlock_key = "C-M-a"

local function bind_lock()
	termo.keymap.root("C-a", "send-keys C-a", { note = "locked: al pane" })
	termo.keymap.root(M.unlock_key, function()
		M.unlock()
	end, { note = "unlock" })
end

function M.lock()
	state.locked = true
	bind_lock()
	-- Con -c: desde el prompt de : el comando corre sin cliente propio.
	termo.cmd("switch-client -c " .. util.quote(termo.eval("#{client_name}")) .. " -T root")
	require("config.statusline").paint("root")
	termo.ui.message("LOCKED: C-a va al pane, %s desbloquea", M.unlock_key)
end

function M.unlock()
	state.locked = false
	termo.keymap.root("C-a", util.to_normal("root"), { note = "normal mode" })
	termo.keymap.del("root", M.unlock_key)
	require("config.statusline").paint("root")
end

-- config.modes vuelve a poner el C-a normal al recargar; si estaba bloqueado
-- se reaplica, sin mensaje: al arrancar puede no haber cliente.
if state.locked then
	bind_lock()
end

return M
