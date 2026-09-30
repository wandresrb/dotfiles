-- El ratón en los modos. Cada tabla mode-* tiene un Any que se traga lo que no
-- conoce, y termo trata los eventos de ratón como teclas: sin esto arrastrar,
-- la rueda y los clics no hacen nada fuera de INSERT. Aquí se copian los
-- bindings de root, y el modo sigue activo después de cada uno.
--
-- Arrastrar y la rueda entran a copy mode, cuyas teclas solo llegan desde
-- root, así que pasan por root como V: @visual_from dice a config.yank a qué
-- cliente devolver a NORMAL al terminar. Si el programa del pane pide el ratón
-- (nvim con mouse=a, Claude Code) el evento va para él y no se sale del modo;
-- Shift+arrastrar usa la selección del terminal.
local M = {}

local enter_copy = "set -gF @visual_from '#{client_name}' ; switch-client -T root ; "

function M.apply(t)
	local stay = " ; switch-client -T " .. t
	local function bind(key, rhs, keep)
		termo.keymap.set(t, key, rhs .. (keep == false and "" or stay), { note = "mouse" })
	end
	bind("MouseDown1Pane", "select-pane -t = ; send-keys -M")
	bind("MouseDown1Status", "switch-client -t =")
	bind("MouseDown1Border", "select-pane -M")
	bind("MouseDown2Pane", "select-pane -t = ; if -F '#{||:#{pane_in_mode},#{mouse_any_flag}}' { send-keys -M } { paste-buffer -p }")
	bind("MouseDrag1Border", "resize-pane -M")
	bind("WheelUpStatus", "previous-window")
	bind("WheelDownStatus", "next-window")
	bind("MouseDrag1Pane",
	    "if -F '#{||:#{pane_in_mode},#{mouse_any_flag}}' { send-keys -M ; switch-client -T " .. t ..
	    " } { " .. enter_copy .. "copy-mode -M }", false)
	bind("WheelUpPane",
	    "if -F '#{||:#{alternate_on},#{pane_in_mode},#{mouse_any_flag}}' { send-keys -M ; switch-client -T " .. t ..
	    " } { " .. enter_copy .. "copy-mode -e }", false)
end

return M
