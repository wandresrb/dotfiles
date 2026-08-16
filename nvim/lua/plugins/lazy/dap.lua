local IGNORED_DIRS = {
  ['meson-private'] = true,
  ['meson-info'] = true,
  ['meson-logs'] = true,
  ['CMakeFiles'] = true,
}

local BUILD_DIRS = { 'build', 'builddir', 'build-asan' }

local function build_dirs(root)
  local found = {}
  for _, name in ipairs(BUILD_DIRS) do
    local dir = vim.fs.joinpath(root, name)
    if vim.fn.isdirectory(dir) == 1 then table.insert(found, dir) end
  end
  return found
end

--- Le pregunta a Meson qué ejecutable produce `source`.
--- Meson genera un binario por archivo (uno por test, uno por problema), así
--- que el archivo abierto ya determina cuál hay que lanzar: no hace falta
--- elegir nada. Devuelve nil si el archivo no pertenece a ningún target
--- ejecutable — el caso típico es estar parado en un header.
local function meson_target_for(source, build_dir)
  local res = vim.system({ 'meson', 'introspect', build_dir, '--targets' }, { text = true }):wait()
  if res.code ~= 0 then return nil end

  local ok, targets = pcall(vim.json.decode, res.stdout)
  if not ok then return nil end

  for _, target in ipairs(targets) do
    if target.type == 'executable' then
      for _, group in ipairs(target.target_sources or {}) do
        for _, src in ipairs(group.sources or {}) do
          if vim.fs.normalize(src) == source then return target.filename[1] end
        end
      end
    end
  end
end

--- El ejecutable que corresponde al buffer actual, vía Meson.
local function executable_for_current_buffer()
  local dap = require 'dap'
  local source = vim.fs.normalize(vim.api.nvim_buf_get_name(0))

  for _, dir in ipairs(build_dirs(vim.fn.getcwd())) do
    local exe = meson_target_for(source, dir)
    if exe then return exe end
  end

  vim.notify(('Ningún target de Meson compila %s. Usá "Elegir ejecutable".'):format(vim.fs.basename(source)), vim.log.levels.WARN)
  return dap.ABORT
end

--- Ejecutables candidatos dentro de un build dir.
--- Los objetos intermedios viven en `<target>.p/` (meson) o `CMakeFiles/`
--- (cmake), y todo lo que no es binario final lleva extensión (.a, .o, .ninja,
--- .json). Con eso alcanza para quedarse solo con los ejecutables.
local function find_executables(root)
  local found = {}
  local function walk(dir)
    local ok, entries = pcall(vim.fs.dir, dir)
    if not ok then return end
    for name, kind in entries do
      local path = vim.fs.joinpath(dir, name)
      if kind == 'directory' then
        if not IGNORED_DIRS[name] and not name:match '%.p$' then walk(path) end
      elseif kind == 'file' and not name:find '%.' and vim.fn.executable(path) == 1 then
        table.insert(found, path)
      end
    end
  end
  walk(root)
  return found
end

--- Menú de ejecutables. Para los casos que la derivación automática no cubre:
--- depurar el binario instrumentado de `build-asan`, o entrar desde un header.
local function pick_executable()
  local dap = require 'dap'
  local root = vim.fn.getcwd()

  local candidates = {}
  for _, dir in ipairs(build_dirs(root)) do
    vim.list_extend(candidates, find_executables(dir))
  end
  table.sort(candidates)

  if #candidates == 0 then
    local path = vim.fn.input('Ejecutable: ', root .. '/', 'file')
    return path ~= '' and path or dap.ABORT
  end

  -- `vim.ui.select` es asíncrono; nvim-dap resuelve la config dentro de una
  -- corrutina, así que se cede el control y se retoma en el callback. El
  -- `vim.schedule` evita el "cannot resume non-suspended coroutine" con los
  -- selectores que responden de forma síncrona.
  local co = coroutine.running()
  vim.ui.select(candidates, {
    prompt = 'Ejecutable a depurar',
    format_item = function(path) return (path:gsub('^' .. vim.pesc(root) .. '/', '')) end,
  }, function(choice)
    vim.schedule(function() coroutine.resume(co, choice) end)
  end)
  return coroutine.yield() or dap.ABORT
end

--- codelldb acepta `stdio` como lista [stdin, stdout, stderr]; los elementos
--- que falten quedan en la terminal. Solo se redirige la entrada.
--- Se deriva del buffer, no del ejecutable elegido: nvim-dap no garantiza en
--- qué orden evalúa los campos de la config, así que depender de `program`
--- sería frágil.
local function stdin_for_current_buffer()
  local source = vim.api.nvim_buf_get_name(0)
  local guess = source:gsub('%.%w+$', '.txt')
  if vim.fn.filereadable(guess) == 1 then return { guess } end

  local path = vim.fn.input('stdin desde: ', vim.fn.getcwd() .. '/', 'file')
  return path ~= '' and { path } or {}
end

return {
  'mfussenegger/nvim-dap',
  dependencies = {
    { 'rcarriga/nvim-dap-ui', dependencies = { 'nvim-neotest/nvim-nio' } },
    'theHamsta/nvim-dap-virtual-text',
  },
  -- OBLIGATORIO para que rustaceanvim ofrezca el codelens de Debug.
  -- rustaceanvim solo anuncia `rust-analyzer.debugSingle` a rust-analyzer si
  -- `package.loaded['dap'] ~= nil` (config/server.lua:69), y esas capabilities
  -- se construyen al crear el cliente, en el FileType de un buffer Rust.
  -- `BufReadPre` dispara ANTES que `FileType`, así que aquí llegamos a tiempo.
  -- Sin esto solo hay un codelens (Run) y `grx` lo ejecuta sin preguntar.
  event = { { event = 'BufReadPre', pattern = '*.rs' } },
  -- En C++ no hay requisito de orden como en Rust: es solo para tener los
  -- breakpoints y el virtual text listos al abrir el archivo.
  ft = { 'c', 'cpp' },
  keys = {
    { '<leader>db', function() require('dap').toggle_breakpoint() end, desc = 'Breakpoint' },
    { '<leader>dc', function() require('dap').continue() end, desc = 'Continuar' },
    { '<leader>di', function() require('dap').step_into() end, desc = 'Step into' },
    { '<leader>do', function() require('dap').step_over() end, desc = 'Step over' },
    { '<leader>du', function() require('dapui').toggle() end, desc = 'UI de debug' },
  },
  config = function()
    local dap, dapui = require 'dap', require 'dapui'
    require('nvim-dap-virtual-text').setup()
    dapui.setup()
    -- Abre/cierra la UI automáticamente con la sesión
    dap.listeners.before.attach.dapui_config = function() dapui.open() end
    dap.listeners.before.launch.dapui_config = function() dapui.open() end
    dap.listeners.before.event_terminated.dapui_config = function() dapui.close() end
    dap.listeners.before.event_exited.dapui_config = function() dapui.close() end

    -- Rust NO se configura acá: rustaceanvim registra su propio adaptador
    -- (`dap.adapters.rustaceanvim`) y arma la config desde cargo. Esto es solo
    -- para C/C++, que no tiene quien lo haga automáticamente.
    dap.adapters.codelldb = {
      type = 'server',
      port = '${port}',
      executable = {
        command = vim.fs.joinpath(vim.fn.stdpath 'data', 'mason', 'bin', 'codelldb'),
        args = { '--port', '${port}' },
      },
    }

    dap.configurations.cpp = {
      {
        name = 'Depurar archivo actual',
        type = 'codelldb',
        request = 'launch',
        program = executable_for_current_buffer,
        cwd = '${workspaceFolder}',
        stopOnEntry = false,
      },
      {
        name = 'Depurar archivo actual (con stdin)',
        type = 'codelldb',
        request = 'launch',
        program = executable_for_current_buffer,
        stdio = stdin_for_current_buffer,
        cwd = '${workspaceFolder}',
        stopOnEntry = false,
      },
      {
        name = 'Elegir ejecutable',
        type = 'codelldb',
        request = 'launch',
        program = pick_executable,
        cwd = '${workspaceFolder}',
        stopOnEntry = false,
      },
      {
        name = 'Adjuntar a proceso',
        type = 'codelldb',
        request = 'attach',
        pid = require('dap.utils').pick_process,
        cwd = '${workspaceFolder}',
      },
    }
    dap.configurations.c = dap.configurations.cpp
  end,
}
