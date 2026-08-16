-- Sessions through `:mksession`, no plugin. One per working directory.
--
-- Saved on exit and restored BY HAND, never on startup: restoring just because you
-- opened Neovim breaks `nvim file.lua`, which would load the session instead.
--
--   <leader>S      restore the one for this directory
--   :SessionSkip   skip saving on exit (for a throwaway session)
--
-- It lives on `<leader>S` and NOT on `<leader>q*`: `<leader>q` is already «close
-- window», and turning it into a prefix would add `timeoutlen` of lag to every
-- press. Skipping the save is rare enough to stay a command instead of a key.

local sessions_dir = vim.fs.joinpath(vim.fn.stdpath 'state', 'sessions')

-- The cwd is flattened into the name: `/` is not valid inside a file name.
local function session_path()
  local cwd = vim.uv.cwd() or vim.fn.getcwd()
  return vim.fs.joinpath(sessions_dir, (cwd:gsub('%W', '_')) .. '.vim')
end

local save_on_exit = true

vim.api.nvim_create_autocmd('VimLeavePre', {
  group = vim.api.nvim_create_augroup('session', { clear = true }),
  callback = function()
    -- Starting with arguments (`nvim file`, git's commit editor, a bare `-c`) must
    -- NOT overwrite the project's good session with a one-buffer one.
    if not save_on_exit or vim.fn.argc(-1) > 0 then return end
    vim.fn.mkdir(sessions_dir, 'p')
    vim.cmd('mksession! ' .. vim.fn.fnameescape(session_path()))
  end,
})

vim.keymap.set('n', '<leader>S', function()
  local file = session_path()
  if not vim.uv.fs_stat(file) then return vim.notify('Sin sesión guardada para ' .. (vim.uv.cwd() or '?'), vim.log.levels.WARN) end
  vim.cmd('silent! source ' .. vim.fn.fnameescape(file))
end, { desc = '[S]esión: restaurar la de este directorio' })

vim.api.nvim_create_user_command('SessionSkip', function()
  save_on_exit = false
  vim.notify('Esta sesión no se guardará al salir', vim.log.levels.INFO)
end, { desc = 'No guardar la sesión al salir' })
