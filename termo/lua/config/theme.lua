-- Temas como :colorscheme de nvim. :theme nombre aplica al instante y lo
-- recuerda en config/slug.lua, el mismo archivo que reescribe `just theme`,
-- así termo va a juego con alacritty, ghostty, zellij y nvim.
local api = termo.api
local util = require("config.util")
local M = {}

-- Los mismos slugs que VALID en just/ide.just.
M.names = { "kanagawa", "catppuccin", "nord", "gruvbox", "rose-pine" }

local slug_file = util.config_dir .. "/lua/config/slug.lua"

-- Siempre del archivo: si `just theme` lo cambió, una recarga lo respeta.
function M.current()
	return require("config.slug")
end

function M.apply(slug)
	local ok, p = pcall(require, "themes." .. slug)
	if not ok or type(p) ~= "table" then
		error("theme: no existe " .. tostring(slug) .. " (" .. table.concat(M.names, ", ") .. ")", 0)
	end
	util.state.palette = p
	util.state.theme = slug
	local o = termo.opt
	o.status_style = "bg=" .. p.bg .. ",fg=" .. p.fg
	o.pane_border_style = "fg=" .. p.surface
	o.message_style = "bg=" .. p.surface .. ",fg=" .. p.msg .. ",bold"
	o.message_command_style = "bg=" .. p.surface .. ",fg=" .. p.accent
	o.mode_style = "bg=" .. p.mode_bg .. ",fg=" .. p.fg .. ",bold"
	o.menu_style = "bg=" .. p.bg .. ",fg=" .. p.fg
	o.menu_selected_style = "bg=" .. p.accent .. ",fg=" .. p.bg .. ",bold"
	o.menu_border_style = "fg=" .. p.accent
	o.popup_border_style = "fg=" .. p.accent
	require("config.statusline").apply(p)
end

-- Aplica y lo deja escrito para el próximo arranque.
function M.set(slug)
	M.apply(slug)
	local ok, err = api.write_file(slug_file, 'return "' .. slug .. '"\n')
	if not ok then
		error("theme: no pude guardar " .. slug_file .. ": " .. tostring(err), 0)
	end
	package.loaded["config.slug"] = slug
	termo.ui.message("tema: %s", slug)
end

function M.menu()
	local items = {}
	for i, name in ipairs(M.names) do
		local label = name == M.current() and name .. " •" or name
		items[#items + 1] = { label, tostring(i), function()
			M.set(name)
		end }
	end
	termo.ui.menu({ title = "Tema", items = items })
end

termo.command.define("theme", function(args)
	if #args == 0 then
		return M.menu()
	end
	M.set(args[1])
end, { nargs = "?", desc = "Tema (:theme [nombre])" })

for _, name in ipairs(M.names) do
	termo.palette.add("Tema: " .. name, function()
		M.set(name)
	end)
end

return M
