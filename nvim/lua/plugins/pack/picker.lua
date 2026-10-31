-- snacks.picker: picker setup, `vim.ui.select` and the LSP `gr*` mappings.
--
-- If you ever switch pickers, this is the ONLY file to touch: the LSP `gr*`
-- mappings live here too. The module is enabled in plugins/pack/snacks.lua, which
-- loads first (the `ordered` list in config/pack.lua) so `Snacks` already exists.

local function map(keys, fn, desc, mode) vim.keymap.set(mode or 'n', keys, fn, { desc = desc }) end

map('<leader>sh', function() Snacks.picker.help() end, '[S]earch [H]elp')
map('<leader>sk', function() Snacks.picker.keymaps() end, '[S]earch [K]eymaps')
map('<leader>sf', function() Snacks.picker.files() end, '[S]earch [F]iles')
map('<leader>ss', function() Snacks.picker.pickers() end, '[S]earch [S]elect Picker')
map('<leader>sw', function() Snacks.picker.grep_word() end, '[S]earch current [W]ord', { 'n', 'v' })
map('<leader>sg', function() Snacks.picker.grep() end, '[S]earch by [G]rep')
map('<leader>sd', function() Snacks.picker.diagnostics() end, '[S]earch [D]iagnostics')
map('<leader>sr', function() Snacks.picker.resume() end, '[S]earch [R]esume')
map('<leader>sc', function() Snacks.picker.commands() end, '[S]earch [C]ommands')
map('<leader>s.', function() Snacks.picker.recent() end, '[S]earch Recent Files')
map('<leader><leader>', function() Snacks.picker.buffers() end, '[ ] Find existing buffers')
map('<leader>s/', function() Snacks.picker.grep_buffers() end, '[S]earch [/] in Open Files')
map('<leader>sn', function() Snacks.picker.files { cwd = vim.fn.stdpath 'config' } end, '[S]earch [N]eovim files')
map('<leader>sp', function() Snacks.picker.projects() end, '[S]earch [P]rojects')
-- Diagnósticos (reemplaza a trouble.nvim): el picker ya filtra, salta y manda al
-- quickfix con <C-q>. La familia `<leader>x` sigue siendo la de diagnósticos.
map('<leader>xx', function() Snacks.picker.diagnostics() end, 'Diagnósticos del proyecto')
map('<leader>xX', function() Snacks.picker.diagnostics_buffer() end, 'Diagnósticos del buffer')
map('<leader>/', function() Snacks.picker.lines() end, '[/] Buscar en el buffer actual')

-- ------------------------------------------------------------
-- `grd`: definition, falling back to the link under the cursor.
--
-- A CSS `@import` is a `documentLink`, NOT a definition: cssls answers
-- `textDocument/definition` with nothing there, so the picker could only say «No
-- results». The link is requested AFTER the definition, and only when that came
-- back empty, because `documentLink` costs 4-20 ms depending on the server.
-- ------------------------------------------------------------

---@return string? uri target of the `documentLink` covering the cursor
local function link_under_cursor(bufnr)
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  row = row - 1
  local params = { textDocument = vim.lsp.util.make_text_document_params(bufnr) }

  for _, client in ipairs(vim.lsp.get_clients { bufnr = bufnr, method = 'textDocument/documentLink' }) do
    local res = client:request_sync('textDocument/documentLink', params, 1000, bufnr)
    for _, link in ipairs(res and res.result or {}) do
      local s, e = link.range.start, link.range['end']
      local after_start = row > s.line or (row == s.line and col >= s.character)
      local before_end = row < e.line or (row == e.line and col < e.character)
      if link.target and after_start and before_end then return link.target end
    end
  end
end

local function follow_link(bufnr)
  local target = link_under_cursor(bufnr)
  if not target then return Snacks.notify.warn('Sin definición ni enlace bajo el cursor', { title = 'grd' }) end
  -- A CSS `url()` can point off disk (fonts, CDN).
  if vim.startswith(target, 'file://') then return vim.cmd.edit(vim.uri_to_fname(target)) end
  vim.ui.open(target)
end

local function goto_definition()
  local bufnr = vim.api.nvim_get_current_buf()
  -- Without this early exit `buf_request_all` warns «method not supported» and
  -- never runs the callback, so the link would never be tried.
  if #vim.lsp.get_clients { bufnr = bufnr, method = 'textDocument/definition' } == 0 then return follow_link(bufnr) end

  local function params(client) return vim.lsp.util.make_position_params(0, client.offset_encoding) end

  vim.lsp.buf_request_all(bufnr, 'textDocument/definition', params, function(results)
    local locations, encoding = {}, nil
    for id, r in pairs(results) do
      if not r.err and r.result and not vim.tbl_isempty(r.result) then
        encoding = encoding or vim.lsp.get_client_by_id(id).offset_encoding
        vim.list_extend(locations, vim.islist(r.result) and r.result or { r.result })
      end
    end

    if #locations == 1 then return vim.lsp.util.show_document(locations[1], encoding, { reuse_win = false }) end
    if #locations > 1 then return Snacks.picker.lsp_definitions() end
    follow_link(bufnr)
  end)
end

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('picker-lsp-attach', { clear = true }),
  callback = function(ev)
    local function bmap(keys, fn, desc) vim.keymap.set('n', keys, fn, { buffer = ev.buf, desc = desc }) end
    bmap('grr', function() Snacks.picker.lsp_references() end, '[G]oto [R]eferences')
    bmap('gri', function() Snacks.picker.lsp_implementations() end, '[G]oto [I]mplementation')
    bmap('grd', goto_definition, '[G]oto [D]efinition')
    bmap('grt', function() Snacks.picker.lsp_type_definitions() end, '[G]oto [T]ype Definition')
    bmap('gO', function() Snacks.picker.lsp_symbols() end, 'Open Document Symbols')
    bmap('gW', function() Snacks.picker.lsp_workspace_symbols() end, 'Open Workspace Symbols')
  end,
})
