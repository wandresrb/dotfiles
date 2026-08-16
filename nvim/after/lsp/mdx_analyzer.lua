-- Override de mdx_analyzer sobre la config que trae nvim-lspconfig.
--
-- Mismo caso que astro: mdx-language-server también es Volar y necesita un
-- `typescript.tsdk` con API JS o aborta el `initialize` (ver `lua/util/tsdk.lua`).
-- Este además NO vendoriza ningún typescript, así que depende del que se
-- encuentre fuera.
--
-- OJO, hay otras dos piezas fuera de este archivo sin las cuales no verás nada:
--
-- 1. La detección de filetype. Nvim no reconoce `.mdx` de fábrica: sin
--    `vim.filetype.add` (config/options.lua) el buffer se queda con filetype
--    vacío y aquí no llega a arrancar nada. El resaltado se apaña registrando
--    el parser de markdown para `mdx` (plugins/pack/treesitter.lua).
--
-- 2. Un parche en el paquete de mason. `vscode-uri` 3.1.0 pasó a exportar solo
--    nombres (`export const {URI,Utils}`), pero `vscode-markdown-languageservice`
--    hace `import uri from 'vscode-uri'`, así que el servidor se caía al
--    arrancar con `does not provide an export named 'default'`. Está pinneado a
--    3.0.7 (dentro del rango `^3.0.7` que pide, y sin campo `exports`, así que
--    ESM cae al build CJS y el import por defecto funciona) en:
--
--      mason/packages/mdx-analyzer/node_modules/@mdx-js/language-server/
--        node_modules/vscode-markdown-languageservice/node_modules/vscode-uri
--
--    Si mason reinstala o actualiza `mdx-analyzer`, ese pin desaparece y el
--    servidor vuelve a caerse en silencio. Para rehacerlo, desde esa carpeta
--    `vscode-markdown-languageservice`: `npm install vscode-uri@3.0.7`.
return {
  before_init = require('util.tsdk').before_init 'mdx-language-server',
}
