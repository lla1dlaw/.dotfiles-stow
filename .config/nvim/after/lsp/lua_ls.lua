-- Override settings only; Neovim 0.11+ merges this on top of nvim-lspconfig defaults.
---@type vim.lsp.Config
return {
	settings = {
		Lua = {
			diagnostics = {
				globals = { "vim" },
				disable = { "trailing-space" },
			},
			codeLens = { enable = true },
			hint = { enable = true, semicolon = "Disable" },
			runtime = {
				version = "LuaJIT",
			},
		},
	},
}
