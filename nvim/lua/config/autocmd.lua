local aug = vim.api.nvim_create_augroup
local cmd = vim.api.nvim_create_autocmd

-- The repo's only build hook: `vim.pack` has no `build = ...` (lazy.nvim's) and
-- fires this event with `data = { kind, spec, path, active }`. It carries a `group`
-- so a `:source` does not stack one copy per run.
--
-- See `:help vim.pack-events`
cmd('PackChanged', {
  group = aug('pack-build', { clear = true }),
  callback = function(ev)
    local name = ev.data.spec.name
    local kind = ev.data.kind
    if kind ~= 'install' and kind ~= 'update' then return end

    if name == 'nvim-treesitter' then
      if not ev.data.active then vim.cmd.packadd 'nvim-treesitter' end
      vim.cmd 'TSUpdate'
      return
    end
  end,
})

--  See `:help lua-guide-autocommands`

-- Highlight when yanking (copying) text
--  Try it with `yap` in normal mode
--  See `:help vim.hl.on_yank()`
cmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = aug('kickstart-highlight-yank', { clear = true }),
  callback = function() vim.hl.on_yank() end,
})
