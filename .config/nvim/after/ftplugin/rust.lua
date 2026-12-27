-- Rust buffer-local keymaps (powered by ridx + native Neovim LSP helpers).
-- Semantic tokens and inlay hints are both enabled for Rust.
local bufnr = vim.api.nvim_get_current_buf()
local ridx = require("pack.ridx_helpers")

local function map(mode, lhs, fn, desc)
	vim.keymap.set(mode, lhs, fn, { buffer = bufnr, silent = true, desc = desc })
end

-- Hover & code actions (native LSP; rounded border)
map("n", "K", function()
	vim.lsp.buf.hover({ border = "rounded" })
end, "[Rust] Hover")
map({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, "[Rust] Code actions")

-- Run & test (via ridx's experimental/runnables)
map("n", "<leader>rr", ridx.runnables, "[Rust] Runnables menu")
map("n", "<leader>rR", ridx.run_under_cursor, "[Rust] Run target under cursor")
map("n", "<leader>rt", ridx.testables, "[Rust] Testables menu")
map("n", "<leader>rT", ridx.related_tests, "[Rust] Related tests")

-- Diagnostics & compiler help
map("n", "<leader>re", ridx.explain_error, "[Rust] Explain compiler error code")
map("n", "<leader>rd", function()
	vim.diagnostic.open_float({ border = "rounded", scope = "line" })
end, "[Rust] Render diagnostic float")
map("n", "<leader>rj", vim.diagnostic.setqflist, "[Rust] Diagnostics to quickfix")

-- Macros & index
map("n", "<leader>rm", ridx.expand_macro, "[Rust] Expand macro (float)")
map("n", "<leader>rM", function()
	ridx.reindex(false)
end, "[Rust] Rebuild ridx index")
map("n", "<leader>rS", ridx.status, "[Rust] ridx status")

-- Navigation & docs
map("n", "<leader>rc", ridx.open_cargo, "[Rust] Open Cargo.toml")
map("n", "<leader>rp", ridx.parent_module, "[Rust] Jump to parent module")
map("n", "<leader>ro", function()
	vim.cmd("RustDocsOpen")
end, "[Rust] Open Rust docs")
map("n", "<leader>rs", vim.lsp.buf.workspace_symbol, "[Rust] Workspace symbols")

-- Crates.io search/install & documentation
map("n", "<leader>ra", function()
	require("pack.rust_crates").search_and_add()
end, "[Crates] Search & add crate (crates.io)")
map("n", "<leader>ri", function()
	require("pack.rust_crates").installed_crates()
end, "[Crates] Installed crates & docs")
map("n", "<leader>rb", function()
	vim.cmd("RustDocsOpen")
end, "[Rust] Browse docs in-buffer")
