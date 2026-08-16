-- Renders markdown in the buffer itself: headings, tables, code blocks, lists and
-- checkboxes. With the ~5,100 nvim-dios lessons edited raw today, this is the best
-- value-for-cost plugin in the whole config.
--
-- `mdx` has to be named in BOTH places (lazy's `ft` and the plugin's `file_types`):
-- it is a filetype local to this config —config/options.lua adds it— and the plugin
-- does not know it out of the box. What paints it is the markdown parser, already
-- registered for mdx in plugins/pack/treesitter.lua.
--
-- No `dependencies` on purpose: treesitter and mini.nvim are installed by vim.pack,
-- and declaring them here would make lazy pull a second copy (same case as
-- todo-comments with plenary).
--
-- The markup is hidden through `conceallevel`; the toggle is `<leader>uc`.
return {
  'MeanderingProgrammer/render-markdown.nvim',
  ft = { 'markdown', 'mdx' },
  opts = {
    file_types = { 'markdown', 'mdx' },
    completions = { lsp = { enabled = true } },
  },
}
