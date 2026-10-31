-- Completado: dos motores según el filetype.
--
--   * NATIVO (nvim 0.12): lenguajes cuyo servidor solo ofrece claves/valores/
--     palabras. `autocomplete` + `vim.lsp.completion`, cero plugins.
--   * blink.cmp: el resto (rust, c/cpp, ts/js/tsx, astro, html/css, lua, swift).
--     Ahí pesan el signature help AUTOMÁTICO al escribir los argumentos (nativo
--     solo tiene `<C-s>` a mano), el ranking entre fuentes y los snippets de
--     friendly-snippets. Con rust-analyzer y clangd, que devuelven miles de ítems,
--     es donde más se nota.
--
-- Mover un lenguaje de bando = añadirlo o quitarlo de esta lista. Nada más.
local native = {}
for _, ft in ipairs { 'json', 'jsonc', 'yaml', 'toml', 'markdown', 'mdx', 'just', 'meson', 'gitcommit' } do
  native[ft] = true
end

-- ------------------------------------------------------------
-- Nativo
--
-- `autocomplete` abre el menú al teclear (como blink), no solo tras un
-- `triggerCharacter`; `complete` pone primero la fuente `o` (omnifunc, que el LSP
-- rellena solo) y luego las palabras del buffer. `lsp.completion.enable` hace
-- falta aunque el menú ya salga: es lo que aplica al aceptar (`<C-y>`) los
-- snippets, los `additionalTextEdits` (imports) y el `completionItem/resolve`
-- del popup de documentación.
-- ------------------------------------------------------------

local group = vim.api.nvim_create_augroup('completion-native', { clear = true })

vim.api.nvim_create_autocmd('FileType', {
  group = group,
  pattern = vim.tbl_keys(native),
  callback = function()
    vim.opt_local.autocomplete = true
    vim.opt_local.complete = 'o,.'
    -- `noselect` es OBLIGATORIO: el LSP abre el menú con `vim.fn.complete()` y sin
    -- él inserta el primer ítem en cuanto aparece, así que al teclear `s` se
    -- escribía `schema` entero y el resto de lo tecleado caía en medio.
    vim.opt_local.completeopt = 'menuone,popup,fuzzy,noselect'
  end,
})

vim.api.nvim_create_autocmd('LspAttach', {
  group = group,
  callback = function(ev)
    if not native[vim.bo[ev.buf].filetype] then return end
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if client and client:supports_method('textDocument/completion', ev.buf) then
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
  end,
})

-- ------------------------------------------------------------
-- blink.cmp, en diferido
--
-- El plugin queda en el runtimepath (vim.pack lo añade en config/pack.lua) pero
-- su `setup()` —que carga el binario de fuzzy en Rust y los snippets— espera al
-- primer `InsertEnter`/`CmdlineEnter`. blink está preparado para esto: si el
-- evento ya pasó, aplica sus keymaps al buffer actual (keymap/init.lua).
--
-- LuaSnip se quitó: con `snippets.preset = 'default'` blink expande con
-- `vim.snippet` y lee friendly-snippets él mismo. LuaSnip solo se usaría con
-- `preset = 'luasnip'`.
--
-- Borders are not declared here: with no `border`, blink falls back to
-- `vim.o.winborder` (config/options.lua), the same source the LSP floats use.
-- ------------------------------------------------------------

vim.api.nvim_create_autocmd({ 'InsertEnter', 'CmdlineEnter' }, {
  group = group,
  once = true,
  callback = function()
    require('blink.cmp').setup {
      -- Apaga teclas, menú y signature help en los filetypes nativos. Sin esto
      -- saldrían DOS menús en el mismo buffer. No afecta a la línea de comandos.
      enabled = function() return not native[vim.bo.filetype] end,
      appearance = { nerd_font_variant = 'mono' },
      completion = {
        documentation = { auto_show = true, auto_show_delay_ms = 200 },
        ghost_text = { enabled = true },
      },
      signature = { enabled = true },
      fuzzy = { implementation = 'prefer_rust_with_warning' },
    }
  end,
})

-- Capabilities de blink (snippets, resolve diferido) para TODOS los servidores.
-- Es lo único de blink que hace falta ANTES del primer buffer: se piden al crear
-- el cliente LSP. No carga la config ni el binario, solo arma una tabla.
vim.lsp.config('*', { capabilities = require('blink.cmp').get_lsp_capabilities() })
