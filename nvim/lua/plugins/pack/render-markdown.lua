-- Renders markdown in the buffer itself: headings, tables, code blocks, lists and
-- checkboxes. With the ~5,100 nvim-dios lessons edited raw today, this is the best
-- value-for-cost plugin in the whole config.
--
-- `mdx` has to be named in `file_types`: it is a filetype local to this config
-- —config/options.lua adds it— and the plugin does not know it out of the box.
-- What paints it is the markdown parser, already registered for mdx in
-- plugins/pack/treesitter.lua.
--
-- The markup is hidden through `conceallevel`; the toggle is `<leader>uc`.
vim.pack.add { 'https://github.com/MeanderingProgrammer/render-markdown.nvim' }

require('render-markdown').setup {
  file_types = { 'markdown', 'mdx' },
  completions = { lsp = { enabled = true } },
}
