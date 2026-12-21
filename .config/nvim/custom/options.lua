vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.guifont = "monospace:h17"

vim.keymap.set("i", "kj", "<Esc>", { silent = true, desc = "Exit insert mode" })
vim.keymap.set("x", "kj", "<Esc>", { silent = true, desc = "Exit visual mode" })

vim.keymap.set("n", "<leader>n", "<cmd>Telescope keymaps<cr>", { desc = "Key Maps" })
vim.keymap.set("n", "<leader>v", "<cmd>VenvSelect<cr>", { desc = "select python virtual environment" })
vim.keymap.set("n", "<space>ti", function()
  local bufnr = vim.api.nvim_get_current_buf()
  vim.lsp.inlay_hint.enable(
    not vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr }),
    { bufnr = bufnr }
  )
end, { desc = "toggle inlay hint" })
