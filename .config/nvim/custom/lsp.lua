-- Only enable manually managed servers when the command is installed.
local manual_servers = { ccls = true, clangd = true, nixd = true }
local function available(server)
  return not manual_servers[server] or vim.fn.executable(server) == 1
end

local lsp = setmetatable({
  enable = function(servers, enable)
    if enable ~= false then
      if type(servers) == "string" then
        if not available(servers) then return end
      else
        servers = vim.tbl_filter(available, servers)
      end
    end
    return vim.lsp.enable(servers, enable)
  end,
}, { __index = vim.lsp })

vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("CustomInlayHints", { clear = true }),
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_inlayHint) then
      vim.lsp.inlay_hint.enable(true, { bufnr = args.buf })
    end
  end,
})

-- Only usr.mason receives this proxy.
return setmetatable({ lsp = lsp }, { __index = vim, __newindex = vim })
