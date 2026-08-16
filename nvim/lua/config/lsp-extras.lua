-- What Neovim 0.12 already ships and only needs turning on. No plugins.
--
-- Everything hangs off a single `LspAttach` and is decided BY CAPABILITY, not by
-- server name: today inlay hints come from astro and ts_ls, and highlighting from
-- all four (cssls, astro, ts_ls, mdx_analyzer). Asking for the capability means
-- adding a server tomorrow does not require touching this file.

local group = vim.api.nvim_create_augroup('lsp-extras', { clear = true })

local function highlight_group(bufnr) return 'lsp-highlight-' .. bufnr end

vim.api.nvim_create_autocmd('LspAttach', {
  group = group,
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if not client then return end

    if client:supports_method('textDocument/inlayHint', ev.buf) then vim.lsp.inlay_hint.enable(true, { bufnr = ev.buf }) end

    -- Highlight the symbol under the cursor, clear it on move. The delay is
    -- `updatetime` (250 ms, in config/options.lua), not an option of its own.
    if client:supports_method('textDocument/documentHighlight', ev.buf) then
      local hl = vim.api.nvim_create_augroup(highlight_group(ev.buf), { clear = true })
      vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, { group = hl, buffer = ev.buf, callback = vim.lsp.buf.document_highlight })
      vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, { group = hl, buffer = ev.buf, callback = vim.lsp.buf.clear_references })
    end
  end,
})

-- Without this the per-buffer augroup outlives the client, and `CursorHold` keeps
-- asking a server that is already gone for highlights.
vim.api.nvim_create_autocmd('LspDetach', {
  group = group,
  callback = function(ev)
    pcall(vim.api.nvim_del_augroup_by_name, highlight_group(ev.buf))
    pcall(vim.lsp.buf.clear_references)
  end,
})
