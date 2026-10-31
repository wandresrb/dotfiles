-- Resalta TODO, FIX, HACK, NOTE... en los comentarios.
--
-- Usa plenary, que ya se instala en config/pack.lua.
vim.pack.add { 'https://github.com/folke/todo-comments.nvim' }

require('todo-comments').setup { signs = false }
