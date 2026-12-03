return {
	{
		"neovim/nvim-lspconfig",
		dependencies = {
			"mason-org/mason.nvim",
			"williamboman/mason-lspconfig.nvim",
		},

		config = function()
			local servers = {
				"lua_ls",
				"rust_analyzer",
				"clangd",
				"bashls",
				"basedpyright",
				"ansiblels",
				"slint_lsp",
				"html",
                "tinymist",
			}

			require("mason-lspconfig").setup({
				ensure_installed = servers,
				automatic_installation = true,
			})

			-- Use the new vim.lsp API to set up global capabilities and enable servers
			vim.lsp.config("*", {
				capabilities = require("blink.cmp").get_lsp_capabilities(),
			})
			vim.lsp.enable(servers)

			-- Disable LSP semantic tokens globally so Treesitter provides instant, stable syntax styling
			vim.api.nvim_create_autocmd("LspAttach", {
				callback = function(args)
					local client = vim.lsp.get_client_by_id(args.data.client_id)
					if client then
						client.server_capabilities.semanticTokensProvider = nil
					end
				end,
			})

			-- Responsive diagnostics display
			vim.diagnostic.config({
				severity_sort = true,
				update_in_insert = false,
			})
		end,
	},
	{
		"mason-org/mason-lspconfig.nvim",
		opts = {},
		dependencies = {
			{ "mason-org/mason.nvim", opts = {} },
			"neovim/nvim-lspconfig",
		},
	},
	{
		"WhoIsSethDaniel/mason-tool-installer.nvim",
		opts = {
			ensure_installed = {
				"shellcheck",
			},
			auto_update = false,
			run_on_start = false,
		},
	},
	{
		"mason-org/mason.nvim",
		opts = {
			ui = {
				icons = {
					package_installed = "✓",
					package_pending = "➜",
					package_uninstalled = "✗",
				},
			},
		},
	},
	{
		"jay-babu/mason-null-ls.nvim",
		opts = {
			ensure_installed = {
				"ruff",
				"prettier",
				"stylua",
				"ansible-lint",
				"eslint-lsp",
			},
			automatic_installation = true,
			handlers = {},
		},
	},
	{
		"nvimtools/none-ls.nvim",
		-- opts = { sources = { -- anything not available with Mason }, },
	},
}
