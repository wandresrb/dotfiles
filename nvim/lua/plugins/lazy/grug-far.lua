-- Project-wide search and replace, with a preview before anything is written.
--
-- The native path almost gets there: `Snacks.picker.grep` fills the quickfix and
-- `:cfdo %s/x/y/ge | update` replaces. But it does it BLIND —writes to disk without
-- showing what will change— and over the ~5,100 nvim-dios lessons a bad regex is
-- only recoverable through git. The preview is why a plugin earns its place here;
-- it is not cosmetic.
--
-- `sR` and not `sr`: `<leader>sr` is already the picker's resume.
return {
  'MagicDuck/grug-far.nvim',
  cmd = 'GrugFar',
  opts = { headerMaxWidth = 80 },
  keys = {
    {
      '<leader>sR',
      function()
        -- Prefill the filter with the buffer's extension: entering from a lesson,
        -- the search starts scoped to `*.mdx` instead of all ~5,100 files.
        local ext = vim.bo.buftype == '' and vim.fn.expand '%:e'
        require('grug-far').open {
          transient = true,
          prefills = { filesFilter = ext and ext ~= '' and ('*.' .. ext) or nil },
        }
      end,
      mode = { 'n', 'x' },
      desc = '[S]earch & [R]eplace en el proyecto',
    },
  },
}
