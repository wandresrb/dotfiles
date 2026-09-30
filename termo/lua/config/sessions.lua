-- Sesiones: Space s en NORMAL (o :session sin argumentos). Un popup con la lista
-- vertical de sesiones vivas, guardadas por resurrect y proyectos sin sesión,
-- como un picker de nvim: j baja, k sube, ⏎ va. n nueva, x cerrar, r renombrar,
-- d olvidar, / filtrar, q o Esc salen.
--
-- El popup es un script de bash que lleva el cursor y los prompts (nueva,
-- renombrar, confirmar, filtrar). Lo que necesita tmux lo escribe en un
-- archivo y lo ejecuta Lua al cerrarse el popup, que se vuelve a abrir tras
-- cerrar, renombrar, olvidar o crear.
local util = require("config.util")
local projects = require("config.projects")
local quote = util.quote
local M = { items = {} }

local PICKER = [==[
rows=$1; out=$2; sel=${3:-1}; current=$4
mapfile -t all < "$rows"
view=("${all[@]}"); filter=""; top=0; msg=""
ACC=$'\033[38;2;'"$5"m; MUT=$'\033[38;2;'"$6"m
printf '\033[?25l'
trap 'printf "\033[?25h"' EXIT
size() { read -r R C < <(stty size); vis=$((R - 4)); }
fld() { IFS=$'\t' read -r "$2" "$3" "$4" <<<"${view[$1]}"; }
render() {
	size
	local n=${#view[@]} i kind name text
	((sel > n)) && sel=$n; ((sel < 1)) && sel=1
	((sel - 1 < top)) && top=$((sel - 1))
	((sel - 1 >= top + vis)) && top=$((sel - vis))
	printf '\033[H\033[J'
	if ((n == 0)); then printf '\n %ssin coincidencias\033[39m\n' "$MUT"; fi
	for ((i = top; i < top + vis && i < n; i++)); do
		fld $i kind name text
		if ((i + 1 == sel)); then printf ' \033[7m%s\033[27m\n' "$text"; else printf ' %s\n' "$text"; fi
	done
	printf '\033[%d;1H\033[K' $((R - 1))
	if [[ -n $msg ]]; then printf ' %s%s\033[39m' "$MUT" "$msg"; msg=""
	else printf ' %s⏎\033[39m ir  %sn\033[39m nueva  %sx\033[39m cerrar  %sr\033[39m renombrar  %sd\033[39m olvidar  %s/\033[39m buscar  %sq\033[39m salir' \
		"$ACC" "$ACC" "$ACC" "$ACC" "$ACC" "$ACC" "$ACC"; fi
	[[ -n $filter ]] && printf '\033[%d;1H\033[K %s/%s\033[39m' "$R" "$ACC" "$filter"
}
ask() {
	printf '\033[%d;1H\033[K\033[?25h' "$R"
	IFS= read -re -p " $1" -i "$2" REPLY
	printf '\033[?25l'
}
finish() { printf '%s' "$1" > "$out"; exit 0; }
filt() {
	local re="" c i q=${filter,,}
	q=${q//[^a-z0-9_-]/}
	for ((i = 0; i < ${#q}; i++)); do re+="${q:i:1}.*"; done
	view=(); local line kind name text
	for line in "${all[@]}"; do
		IFS=$'\t' read -r kind name text <<<"$line"
		[[ -z $re || ${name,,} =~ $re ]] && view+=("$line")
	done
	sel=1; top=0
}
while :; do
	render
	IFS= read -rsn1 k || break
	if [[ $k == $'\e' ]]; then
		IFS= read -rsn2 -t 0.02 rest; k+=$rest
		[[ $k == $'\e' ]] && k=ESC
	fi
	n=${#view[@]}
	case "$k" in
	j | $'\e[B') ((sel < n)) && ((sel++)) ;;
	k | $'\e[A') ((sel > 1)) && ((sel--)) ;;
	g) sel=1 ;;
	G) sel=$n ;;
	q | ESC) [[ -n $filter ]] && { filter=""; filt; } || exit 0 ;;
	'' | l) ((n > 0)) && { fld $((sel - 1)) kind name text; finish "go	$name"; } ;;
	n) ask "nueva sesión: " ""; [[ -n $REPLY ]] && finish "new	$REPLY" ;;
	x)
		((n > 0)) || continue; fld $((sel - 1)) kind name text
		if [[ $kind != live ]]; then msg="solo se cierran las vivas"
		elif [[ $name == "$current" ]]; then msg="estás en $name; cámbiate antes de cerrarla"
		else
			printf '\033[%d;1H\033[K ¿Cerrar %s? (y/N) ' "$R" "$name"; IFS= read -rsn1 a
			[[ $a == y ]] && finish "kill	$name"
		fi ;;
	r)
		((n > 0)) || continue; fld $((sel - 1)) kind name text
		if [[ $kind != live ]]; then msg="solo se renombran las vivas"
		else ask "renombrar: " "$name"; [[ -n $REPLY && $REPLY != "$name" ]] && finish "rename	$name	$REPLY"; fi ;;
	d)
		((n > 0)) || continue; fld $((sel - 1)) kind name text
		if [[ $kind != saved ]]; then msg="solo se olvidan las guardadas"; else finish "forget	$name"; fi ;;
	/) ask "/" "$filter"; filter=$REPLY; filt ;;
	esac
done
]==]

local function rgb(hex)
	return tonumber(hex:sub(2, 3), 16) .. ";" .. tonumber(hex:sub(4, 5), 16) .. ";" .. tonumber(hex:sub(6, 7), 16)
end

local function fg(hex)
	return "\27[38;2;" .. rgb(hex) .. "m"
end

local function width(s)
	return select(2, s:gsub("[^\128-\191]", ""))
end

local KIND = { live = "activa", saved = "guardada", new = "proyecto" }

-- Una fila: kind, nombre y el texto ya pintado, del mismo ancho todas para que
-- lo elegido (reverse) sea un bloque.
local function render_rows(items, current, p)
	local icons = util.icons
	local marks = {
		live = fg(p.green) .. icons.live,
		saved = fg(p.yellow) .. icons.saved,
		new = fg(p.muted) .. icons.project,
	}
	local name_w = 0
	for _, item in ipairs(items) do
		name_w = math.max(name_w, width(item.name))
	end
	local lines = {}
	for _, item in ipairs(items) do
		local name = item.name == current and ("\27[1m" .. item.name .. "\27[22m") or item.name
		local text = " " .. marks[item.kind] .. "\27[39m " .. name .. (" "):rep(name_w - width(item.name)) ..
		    "  " .. fg(p.muted) .. KIND[item.kind] .. (" "):rep(8 - width(KIND[item.kind])) .. "\27[39m "
		lines[#lines + 1] = item.kind .. "\t" .. item.name .. "\t" .. text
	end
	return lines, name_w
end

local function find(name)
	for _, item in ipairs(M.items) do
		if item.name == name then
			return item
		end
	end
end

local function to_root()
	return "switch-client -c " .. quote(M.client) .. " -T root"
end

local function to_normal()
	termo.cmd("switch-client -c " .. quote(M.client) .. " -T mode-normal")
end

-- Ejecuta lo que pidió el popup. Tras cerrar, renombrar, olvidar o crear se
-- vuelve a abrir la lista con la sesión afectada elegida.
local function act(line)
	local action, a, b = line:match("^([^\t]*)\t?([^\t]*)\t?([^\t]*)")
	local item = find(a)
	if action == "go" and item then
		if item.kind == "saved" then
			local ok, err = termo.session.revive(item.name)
			if not ok then
				to_normal()
				return termo.ui.message("sesión: %s", tostring(err))
			end
		elseif item.kind == "new" then
			termo.cmd("new-session -d -s " .. quote(item.name) .. " -c " .. quote(item.dir))
		end
		termo.cmd("switch-client -c " .. quote(M.client) .. " -t " .. quote("=" .. item.name) .. " ; " .. to_root())
	elseif action == "new" then
		local name = a:gsub("[.:]", "_")
		termo.cmd("new-session -d -s " .. quote(name) .. " -c " .. quote(os.getenv("HOME")) ..
		    " ; switch-client -c " .. quote(M.client) .. " -t " .. quote("=" .. name) .. " ; " .. to_root())
	elseif action == "kill" and item then
		termo.cmd("kill-session -t " .. quote("=" .. item.name))
		termo.defer(150, function()
			M.open(nil, M.client, M.size)
		end)
	elseif action == "rename" and item then
		local name = b:gsub("[.:]", "_")
		termo.cmd("rename-session -t " .. quote("=" .. item.name) .. " -- " .. quote(name))
		if item.name == M.current then
			M.current = name
		end
		termo.defer(150, function()
			M.open(name, M.client, M.size)
		end)
	elseif action == "forget" and item then
		termo.session.del(item.name)
		termo.defer(50, function()
			M.open(nil, M.client, M.size)
		end)
	else
		to_normal()
	end
end

-- client y size solo los pasa la reapertura: desde un temporizador no hay
-- cliente y #{client_name} no dice nada.
function M.open(keep, client, size)
	if client == nil then
		M.client = termo.eval("#{client_name}")
		M.size = { tonumber(termo.eval("#{client_width}")) or 80, tonumber(termo.eval("#{client_height}")) or 24 }
		M.current = termo.eval("#{session_name}")
	end
	projects.scan(function(items)
		M.items = items
		local p = util.state.palette or require("themes.kanagawa")
		local lines, name_w = render_rows(items, M.current, p)
		local rows_file, out = os.tmpname(), os.tmpname()
		local f = io.open(rows_file, "w")
		if f == nil then
			return
		end
		f:write(table.concat(lines, "\n"), "\n")
		f:close()
		os.remove(out)
		local sel = 1
		for i, item in ipairs(items) do
			if item.name == (keep or M.current) then
				sel = i
			end
		end
		local cols, rows = M.size[1], M.size[2]
		local w = math.min(math.max(name_w + 20, 50), cols - 4)
		local h = math.min(#items + 4, rows - 4)
		termo.ui.popup({
			cmd = { "bash", "-c", PICKER, "sessions", rows_file, out, tostring(sel), M.current,
			    rgb(p.accent), rgb(p.muted) },
			w = w,
			h = math.max(h, 6),
			x = math.floor((cols - w) / 2),
			y = math.floor((rows - math.max(h, 6)) / 2),
			title = " SESSION ",
			client = M.client,
			on_close = function()
				local r = io.open(out)
				local line = r and r:read("*a") or ""
				if r then
					r:close()
				end
				os.remove(rows_file)
				os.remove(out)
				act(line)
			end,
		})
	end)
end

termo.command.define("project", function()
	M.open()
end, { nargs = 0, desc = "Sesiones y proyectos  (Space s)" })

return M
