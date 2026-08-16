-- Treesitter: parsers, highlight, folds, indent, y autotag (que lo usa).

-- Without a language's parser there is NO treesitter highlighting, no folds, no
-- mini.ai textobjects (`af`, `if`, `ac`…), and nvim-ts-autotag stops closing tags
-- SILENTLY. The whole nvim-dios stack was missing —astro, typescript, tsx, css—, so
-- that project was being edited with vim's classic syntax.
--
-- `javascript`, `jsdoc` and `regex` are never opened by hand: they are the
-- injections typescript, tsx and astro ask for underneath.
require('nvim-treesitter').install {
  'astro',
  'bash',
  'c',
  'css',
  'diff',
  'html',
  'javascript',
  'jsdoc',
  'just',
  'lua',
  'luadoc',
  'markdown',
  'markdown_inline',
  'query',
  'regex',
  'rust',
  'swift',
  'tsx',
  'typescript',
  'vim',
  'vimdoc',
  'yaml',
}

-- No hay parser de `mdx` en nvim-treesitter, y el filetype es propio
-- (config/options.lua lo añade para que arranque mdx_analyzer). Sin este
-- registro, el autocmd de abajo no resuelve lenguaje y los .mdx se quedan SIN
-- resaltado. Con él usan el parser de markdown: el JSX incrustado no se colorea
-- como tal, pero el resto del archivo se lee.
vim.treesitter.language.register('markdown', 'mdx')

-- OJO: `FileType` va por FILETYPE, no por nombre de parser (`markdown_inline`,
-- `luadoc`, `query` o `diff` no son filetypes). Por eso el lenguaje se resuelve
-- en el callback en vez de filtrar con `pattern = parsers`.
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('treesitter-attach', { clear = true }),
  callback = function(args)
    local lang = vim.treesitter.language.get_lang(args.match)
    if not lang or not vim.treesitter.language.add(lang) then return end

    vim.treesitter.start(args.buf, lang)

    -- `vim.wo[0][0]` y no `vim.wo`: fija la opción window-local PARA ESTE
    -- BUFFER. Con `vim.wo` a secas, al abrir otro archivo en la misma ventana
    -- se arrastran el foldmethod/foldexpr de treesitter aunque ese buffer no
    -- tenga parser. Requiere `foldlevelstart = 99` (config/options.lua) o los
    -- archivos se abren plegados.
    vim.wo[0][0].foldexpr = 'v:lua.vim.treesitter.foldexpr()'
    vim.wo[0][0].foldmethod = 'expr'

    -- Sin query de `indents`, el indentexpr de treesitter no aporta nada
    -- y el fallback nativo de vim es mejor.
    if vim.treesitter.query.get(lang, 'indents') then vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()" end
  end,
})

-- Cierra y renombra etiquetas HTML/JSX en pareja (necesita los parsers html/tsx).
require('nvim-ts-autotag').setup {
  opts = {
    enable_close = true,
    enable_rename = true,
    enable_close_on_slash = false, -- off: duplicaría el cierre
  },
}
