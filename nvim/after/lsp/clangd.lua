-- clangd para C/C++ con Meson.
--
-- Meson escribe `compile_commands.json` DENTRO del build dir, no en la raíz.
-- clangd solo mira en `<raíz>/build/`; con `builddir` (el nombre que usa la
-- documentación de Meson) o `build-asan` no encuentra nada y trata cada archivo
-- con flags por defecto: includes sin resolver y errores falsos por todos lados.
-- Por eso `cmd` es una función: apunta `--compile-commands-dir` al primer build
-- dir que tenga la base de datos.
local BUILD_DIRS = { 'build', 'builddir', 'build-asan' }

return {
  cmd = function(dispatchers, config)
    local args = {
      'clangd',
      '--background-index',
      '--clang-tidy',
      -- Añade el #include que falta al aceptar un símbolo («include what you use»).
      '--header-insertion=iwyu',
      -- Firma completa en el menú en vez de solo el nombre.
      '--completion-style=detailed',
      -- Lee `.clangd` del proyecto (flags extra, diagnósticos a medida).
      '--enable-config',
      -- Sin esto, con g++ en `compile_commands.json` clangd no encuentra la
      -- libstdc++ del toolchain real y marca `<vector>` como inexistente.
      '--query-driver=/usr/bin/*,/usr/local/bin/*,/home/linuxbrew/.linuxbrew/bin/*',
    }

    local root = config.root_dir
    if root then
      for _, dir in ipairs(BUILD_DIRS) do
        if vim.uv.fs_stat(vim.fs.joinpath(root, dir, 'compile_commands.json')) then
          table.insert(args, '--compile-commands-dir=' .. vim.fs.joinpath(root, dir))
          break
        end
      end
    end

    return vim.lsp.rpc.start(args, dispatchers, { cwd = root, env = config.cmd_env })
  end,
  filetypes = { 'c', 'cpp', 'objc', 'objcpp' },
  -- `compile_commands.json` en la raíz solo existe si se enlazó a mano; en Meson lo
  -- normal es `.git`. `meson.build` queda de último recurso para repos sin git.
  root_markers = { 'compile_commands.json', '.clangd', '.git', 'meson.build' },
  on_attach = function(client, bufnr)
    -- .c <-> .h / .cpp <-> .hpp. Extensión propia de clangd, no está en el LSP base.
    vim.keymap.set('n', '<leader>ch', function()
      local params = vim.lsp.util.make_text_document_params(bufnr)
      client:request('textDocument/switchSourceHeader', params, function(err, uri)
        if err then return vim.notify(err.message, vim.log.levels.ERROR) end
        if not uri or uri == '' then return vim.notify('Sin archivo par (header/fuente)', vim.log.levels.WARN) end
        vim.cmd.edit(vim.uri_to_fname(uri))
      end, bufnr)
    end, { buffer = bufnr, desc = '[C]ode: cambiar [h]eader/fuente' })
  end,
}
