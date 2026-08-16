-- Override de astro sobre la config que trae nvim-lspconfig.
--
-- astro-ls está construido sobre Volar: sin un `typescript.tsdk` que apunte a
-- una API JS de TypeScript aborta el `initialize` y el cliente no arranca. El
-- typescript de este proyecto es 7.x (port nativo en Go) y ya no la trae, así
-- que la ruta hay que buscarla, no construirla. El porqué y la lista de
-- candidatos están en `lua/util/tsdk.lua`.
return {
  before_init = require('util.tsdk').before_init 'astro-ls',
}
