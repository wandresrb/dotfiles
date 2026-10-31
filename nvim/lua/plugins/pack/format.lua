-- Formateo (conform) y linting (nvim-lint).

require('conform').setup {
  notify_on_error = false,
  -- Without this, `<leader>f` did NOTHING for the filetypes missing below: conform
  -- does not fall back to the LSP on its own. With `fallback` it uses the server
  -- when no tool is declared, which is exactly the `.astro` case (see below).
  default_format_opts = { lsp_format = 'fallback' },
  formatters_by_ft = {
    lua = { 'stylua' },
    rust = { 'rustfmt' },
    swift = { 'swift_format' },

    -- oxfmt, the Oxc formatter — same shop as Vite and rolldown, which Astro
    -- already uses underneath. Declared explicitly instead of leaving it to
    -- `lsp_format` because in a `.ts` buffer TWO servers format (ts_ls and oxfmt
    -- itself) and the pick would be arbitrary.
    --
    -- It needs `.oxfmtrc.json` in the project: conform uses it to set `cwd`, and
    -- without it oxfmt formats with its defaults (double quotes, width 80).
    typescript = { 'oxfmt' },
    typescriptreact = { 'oxfmt' },
    javascript = { 'oxfmt' },
    javascriptreact = { 'oxfmt' },
    css = { 'oxfmt' },
    json = { 'oxfmt' },
    jsonc = { 'oxfmt' },
    yaml = { 'oxfmt' },

    -- `astro` is deliberately NOT here: oxfmt does not support it (its own
    -- compatibility table marks it as waiting on a Prettier plugin). With no entry
    -- it falls back to the LSP and astro-ls formats it, which underneath is
    -- prettier + prettier-plugin-astro — both must be in the project.
    --
    -- `mdx` neither: oxfmt would reformat ~5,100 lessons of prose.
  },
  formatters = {
    -- Only in projects that opted into oxfmt. Without `.oxfmtrc.json` it does not
    -- run —instead of reformatting with its defaults, double quotes and width 80—
    -- and `<leader>f` falls back to the LSP formatter, as before.
    oxfmt = { require_cwd = true },

    -- swift-format viene DENTRO del toolchain de Xcode y no está en $PATH:
    -- el builtin de conform (`command = 'swift-format'`) no lo encuentra nunca
    -- y <leader>f no hacía nada. Se invoca vía `xcrun`, igual que
    -- sourcekit-lsp (ver after/lsp/sourcekit.lua).
    --
    -- El builtin además usa `--in-place` sobre el archivo en disco; aquí va por
    -- stdin (`-`) para que funcione con el buffer sin guardar. `--assume-filename`
    -- es lo que le da la ruta real: la necesita tanto para los diagnósticos como
    -- para descubrir el `.swift-format` más cercano subiendo directorios.
    swift_format = {
      command = 'xcrun',
      args = { 'swift-format', 'format', '--assume-filename', '$FILENAME', '-' },
      stdin = true,
    },
  },
  -- Solo formatea al guardar los filetypes de esta lista; el resto, a mano
  -- con <leader>f.
  format_on_save = function(bufnr)
    local ft = vim.bo[bufnr].filetype
    -- C/C++ pasan por clangd (`lsp_format = 'fallback'`), que sin `.clang-format`
    -- cae al estilo LLVM y reescribiría el archivo entero. Solo se formatea al
    -- guardar si el proyecto declara su estilo, igual que oxfmt/biome.
    if ft == 'c' or ft == 'cpp' then
      local name = vim.api.nvim_buf_get_name(bufnr)
      local has_style = name ~= '' and vim.fs.find({ '.clang-format', '_clang-format' }, { path = name, upward = true })[1] ~= nil
      return has_style and { timeout_ms = 1000 } or nil
    end
    local enabled = { lua = true, rust = true }
    return enabled[ft] and { timeout_ms = 500 } or nil
  end,
}

vim.keymap.set({ 'n', 'v' }, '<leader>f', function() require('conform').format { async = true } end, { desc = '[F]ormat buffer' })

-- Linting with biome. Its binary goes in `ensure_installed` (plugins/pack/lsp.lua),
-- and nvim-lint prefers the project's `node_modules/.bin/biome` when there is one.
--
-- `astro` is deliberately absent: biome only reads the frontmatter of a `.astro`,
-- never the template, so every import used in the markup looks dead. Measured on
-- nvim-dios: 217 warnings across 53 files, 215 of them false. On `.ts`/`.tsx` the
-- same run gives 46 findings and ZERO of that noise.
require('lint').linters_by_ft = {
  typescript = { 'biomejs' },
  typescriptreact = { 'biomejs' },
  javascript = { 'biomejs' },
  javascriptreact = { 'biomejs' },
  css = { 'biomejs' },
}

-- Same guard as oxfmt's `require_cwd`: without a `biome.json` above the file the
-- linter does not run, instead of reporting against biome's defaults in every
-- project you happen to open. nvim-lint has no `condition`, hence the filter.
local function biome_project(bufnr)
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == '' then return false end
  return vim.fs.find({ 'biome.json', 'biome.jsonc' }, { path = name, upward = true })[1] ~= nil
end

vim.api.nvim_create_autocmd('BufWritePost', {
  group = vim.api.nvim_create_augroup('nvim-lint', { clear = true }),
  callback = function(ev)
    require('lint').try_lint(nil, {
      filter = function(linter) return linter.name ~= 'biomejs' or biome_project(ev.buf) end,
    })
  end,
})
