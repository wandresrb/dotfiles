-- Localiza un TypeScript con API JS para los servidores LSP basados en Volar
-- (astro, mdx). Lo usan `after/lsp/astro.lua` y `after/lsp/mdx_analyzer.lua`.
--
-- EL PROBLEMA
-- Estos servidores cargan la API JS de TypeScript (`typescript.js` o
-- `tsserverlibrary.js`) por el init option `typescript.tsdk`, y ABORTAN el
-- `initialize` si no la encuentran. No hay fallback: el cliente ni llega a
-- existir, no sale en `:checkhealth vim.lsp`, y el único rastro es un
-- `RPC[Error] ... Can't find typescript.js` que se pierde entre mensajes.
--
-- TypeScript 7 es el port nativo (Go) y su paquete npm ya NO trae esa API: su
-- `lib/` solo tiene `tsc.js`. Ahora mismo son 7.x el typescript del proyecto,
-- el que mason vendoriza dentro de astro-language-server y el global de bun —
-- o sea, TODOS los candidatos "obvios" están rotos.
--
-- LA SOLUCIÓN
-- El tsdk se BUSCA entre candidatos comprobando que el archivo exista, en vez
-- de construir una ruta a ciegas. Hoy gana el 6.x que mason vendoriza dentro
-- de typescript-language-server (está en `servers`, así que mason-tool-installer
-- lo mantiene instalado). El día que el proyecto o mason vuelvan a traer una
-- API JS se coge esa sola, sin tocar este archivo.

local M = {}

local mason_packages = vim.fs.joinpath(vim.fn.stdpath 'data', 'mason', 'packages')

-- Volar acepta cualquiera de los dos nombres; `typescript.js` es el de TS >= 5.
local function has_js_api(dir)
  for _, lib in ipairs { 'typescript.js', 'tsserverlibrary.js' } do
    if vim.uv.fs_stat(vim.fs.joinpath(dir, lib)) then return true end
  end
  return false
end

---@param root string? raíz del proyecto (`config.root_dir`)
---@return string? tsdk primer candidato que existe de verdad
function M.resolve(root)
  local candidates = {}
  local function add(dir)
    if dir and dir ~= '' then candidates[#candidates + 1] = dir end
  end

  add(vim.g.lsp_tsdk) -- escotilla para forzar uno a mano
  if root then add(vim.fs.joinpath(root, 'node_modules', 'typescript', 'lib')) end
  for _, pkg in ipairs { 'astro-language-server', 'mdx-analyzer', 'typescript-language-server' } do
    add(vim.fs.joinpath(mason_packages, pkg, 'node_modules', 'typescript', 'lib'))
  end

  for _, dir in ipairs(candidates) do
    if has_js_api(dir) then return dir end
  end
end

-- Devuelve un `before_init` listo para poner en la config del servidor.
--
-- Escribe en `params`, NO en `config`: `initializationOptions` se copia de
-- `config.init_options` ANTES de invocar este callback (client.lua:564, la
-- llamada está en la 571), así que reasignar `config.init_options` aquí no
-- llega a viajar. `params` sí es el objeto que se manda en el `initialize`.
--
-- La búsqueda va aquí y no en `init_options` para poder leer `config.root_dir`:
-- el proyecto correcto es el del buffer, no el directorio donde arrancó nvim.
---@param server string nombre para el aviso si no aparece ningún tsdk
function M.before_init(server)
  return function(params, config)
    local tsdk = M.resolve(config.root_dir)
    if not tsdk then
      local msg = '%s: ningún TypeScript con API JS. TypeScript 7 ya no la trae: instala uno 6.x o apunta `vim.g.lsp_tsdk` a su `lib/`.'
      vim.notify(msg:format(server), vim.log.levels.ERROR)
      return
    end
    params.initializationOptions = vim.tbl_deep_extend('force', params.initializationOptions or {}, { typescript = { tsdk = tsdk } })
  end
end

return M
