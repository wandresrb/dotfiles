-- :checkhealth, como el de nvim: qué herramientas externas hay, qué habilita
-- cada una y qué pasa si falta. Todo tiene alternativa. El PATH que se mira es
-- el del servidor, el que tenía al arrancar: una herramienta recién instalada
-- no aparece hasta reiniciarlo (termo kill-server; resurrect guarda las sesiones).
local api = termo.api
local util = require("config.util")
local pick = require("config.pick")
local M = {}

-- { binario, para qué, qué pasa sin él }
local tools = {
	{ "fzf", "pickers: Space o z / u b y", "no hay pickers; la paleta y las sesiones siguen" },
	{ "fd", "Space o y Space z: archivos y carpetas", "el picker de archivos no lista nada" },
	{ "bat", "vista previa de archivos", "el picker de archivos sin vista previa" },
	{ "zoxide", "Space z: carpetas más usadas", "solo salen las carpetas de ~/repos" },
	{ "rg", "buscar en el proyecto (desde nvim y el shell)", "nada dentro de termo" },
	{ "git", "rama en la barra (lee .git/HEAD), lazygit, delta", "sin rama en la barra" },
	{ "wl-copy", "portapapeles de Wayland si la terminal no soporta OSC 52", "se copia por OSC 52" },
	{ "xdg-open", "Space u: abrir URLs", "las URLs solo se copian" },
	{ "less", ":help y :checkhealth", "sin :help" },
	{ "nvim", "abrir archivos desde el picker", "el picker abre con vim o no abre" },
	{ "lazygit", ":pop lazygit", "solo falla ese comando" },
	{ "delta", "diffs de git con colores", "diffs sin colores" },
}

local function which(name)
	return pick.which(name)
end

local function line(kind, text, note)
	local mark = ({ ok = "\27[32m✓", warn = "\27[33m!", bad = "\27[31m✗" })[kind]
	return mark .. "\27[0m " .. text .. (note and ("  \27[2m" .. note .. "\27[0m") or "")
end

local function opt(name)
	return api.eval("#{" .. name .. "}")
end

function M.report()
	local out = { "\27[1mtermo " .. api.version() .. "\27[0m  ·  :checkhealth", "" }
	local function h(title)
		out[#out + 1] = "\27[1;34m" .. title .. "\27[0m"
	end

	h("Herramientas externas")
	for _, t in ipairs(tools) do
		if which(t[1]) then
			out[#out + 1] = line("ok", t[1], t[2])
		else
			out[#out + 1] = line("warn", t[1] .. " no está en el PATH", "sin él: " .. t[3])
		end
	end
	out[#out + 1] = ""

	h("Portapapeles y terminal")
	local clip = opt("set-clipboard")
	out[#out + 1] = line(clip == "on" and "ok" or "warn", "set-clipboard = " .. clip,
	    clip == "on" and "copiar llega al portapapeles por OSC 52" or "con on, copiar llega a la terminal")
	local cc = opt("copy-command")
	out[#out + 1] = line("ok", "copy-command = " .. (cc ~= "" and cc or "(vacío)"),
	    "solo lo usan los copy-pipe; y copia por OSC 52 de todos modos")
	out[#out + 1] = line(opt("mouse") == "on" and "ok" or "warn", "mouse = " .. opt("mouse"),
	    "Shift+arrastrar usa la selección de la terminal")
	local term = opt("client_termname")
	out[#out + 1] = line(term ~= "" and "ok" or "warn", "TERM del cliente: " .. (term ~= "" and term or "(sin cliente)"))
	local feat = opt("client_features")
	out[#out + 1] = line(feat:find("clipboard") and "ok" or "warn", "features del cliente: " ..
	    (feat ~= "" and feat or "(ninguna)"), feat:find("clipboard") and nil or "sin clipboard, OSC 52 puede no llegar")
	out[#out + 1] = line(os.getenv("WAYLAND_DISPLAY") and "ok" or "warn",
	    "WAYLAND_DISPLAY del servidor: " .. tostring(os.getenv("WAYLAND_DISPLAY")),
	    "wl-copy lo necesita; si no está, arranca el servidor desde la terminal")
	out[#out + 1] = ""

	h("Configuración")
	out[#out + 1] = line("ok", "config: " .. util.config_dir)
	out[#out + 1] = line(util.state.theme and "ok" or "warn", "tema: " .. tostring(util.state.theme))
	out[#out + 1] = line(opt("mode-keys") == "vi" and "ok" or "warn", "mode-keys = " .. opt("mode-keys"),
	    "las teclas de copy mode")
	local docs = util.config_dir .. "/doc/index.txt"
	local f = io.open(docs)
	if f then
		f:close()
	end
	out[#out + 1] = line(f and "ok" or "bad", ":help: " .. util.config_dir .. "/doc", f and nil or "falta doc/index.txt")
	out[#out + 1] = ""
	out[#out + 1] = "\27[2mq cierra · / busca\27[0m"
	return out
end

function M.open()
	if not which("less") then
		return termo.ui.message("checkhealth: falta less; instálalo para ver el informe")
	end
	local file = os.tmpname()
	local f = io.open(file, "w")
	if f == nil then
		return
	end
	f:write(table.concat(M.report(), "\n"), "\n")
	f:close()
	local w, h = util.client_size(0.8)
	termo.ui.popup({
		cmd = { "bash", "-c", 'less -R "$1"; rm -f "$1"', "health", file },
		w = math.max(w, 60),
		h = math.max(h, 12),
		title = " checkhealth · q cierra ",
	})
end

return M
