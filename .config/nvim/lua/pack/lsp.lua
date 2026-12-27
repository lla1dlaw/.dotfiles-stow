return function(pack)
	-- Diagnostics: native virtual_text disabled because tiny-inline-diagnostic.nvim renders them.
	-- Sorted by severity (ERROR -> WARN -> INFO -> HINT) across signs, floats, and quickfix.
	vim.diagnostic.config({
		severity_sort = true,
		update_in_insert = false,
		virtual_text = false,
		float = {
			border = "rounded",
			source = "if_many",
			header = "",
			prefix = "",
			severity_sort = true,
		},
	})

	-- Selective semantic tokens: keep enabled for Rust (and general LSPs),
	-- disable only where Treesitter gives cleaner JSX/TSX/HTML highlighting.
	local disable_semantic_tokens = {
		html = true,
		ts_ls = true,
		["typescript-tools"] = true,
	}

	vim.api.nvim_create_autocmd("LspAttach", {
		group = vim.api.nvim_create_augroup("UserSemanticTokens", { clear = true }),
		callback = function(ev)
			local client = vim.lsp.get_client_by_id(ev.data.client_id)
			if client and disable_semantic_tokens[client.name] then
				client.server_capabilities.semanticTokensProvider = nil
			end
		end,
	})

	-- ridx (Rust LSP) is configured directly in lua/pack/rust.lua
	local servers = {
		"lua_ls",
		"clangd",
		"bashls",
		"basedpyright",
		"ansiblels",
		"slint_lsp",
		"html",
		"tinymist",
		"systemd_lsp",
		"tailwindcss",
		"eslint",
		"ruff",
	}

	local mason_servers = servers

	local lsp_loaded = false
	local function load_lsp()
		if lsp_loaded then
			return
		end
		lsp_loaded = true

		pack.packadd("nvim-lspconfig")
		pack.packadd("mason.nvim")
		pack.packadd("mason-lspconfig.nvim")
		pack.packadd("mason-tool-installer.nvim")

		require("mason").setup({
			ui = {
				icons = {
					package_installed = "✓",
					package_pending = "➜",
					package_uninstalled = "✗",
				},
			},
		})

		-- mason-lspconfig v2 automatically calls vim.lsp.enable() for installed servers.
		-- Exclude rust_analyzer because ridx is the configured Rust LSP (lua/pack/rust.lua).
		require("mason-lspconfig").setup({
			ensure_installed = mason_servers,
			automatic_enable = {
				exclude = { "rust_analyzer" },
			},
		})

		require("mason-tool-installer").setup({
			ensure_installed = {
				"shellcheck",
				"stylua",
				"prettier",
				"ansible-lint",
				"ruff",
			},
			auto_update = false,
			run_on_start = true,
		})

		-- Explicitly enable all servers (covers system-installed binaries like rustup's rust-analyzer)
		vim.lsp.enable(servers)
	end

	pack.on_event({ "BufReadPre", "BufNewFile" }, load_lsp)
	pack.on_cmd({
		"Mason",
		"MasonInstall",
		"MasonUpdate",
		"MasonToolsInstall",
		"MasonToolsUpdate",
		"LspInfo",
		"LspRestart",
		"LspStart",
		"LspStop",
	}, load_lsp)

	-- Formatting via conform.nvim (replaces none-ls + mason-null-ls with minimal startup cost)
	local conform_loaded = false
	local function load_conform()
		if conform_loaded then
			return
		end
		conform_loaded = true
		pack.packadd("conform.nvim")
		require("conform").setup({
			formatters_by_ft = {
				lua = { "stylua" },
				python = { "ruff_format" },
				rust = { "rustfmt" },
				javascript = { "prettier" },
				javascriptreact = { "prettier" },
				typescript = { "prettier" },
				typescriptreact = { "prettier" },
				html = { "prettier" },
				css = { "prettier" },
				json = { "prettier" },
				yaml = { "prettier" },
				markdown = { "prettier" },
			},
			default_format_opts = {
				lsp_format = "fallback",
			},
		})
	end

	pack.on_cmd({ "ConformInfo" }, load_conform)
	pack.on_event("BufWritePre", load_conform)
	-- Also expose `<leader>gf` on non-LSP buffers (e.g. JSON/YAML formatted by prettier)
	pack.on_key("n", "<leader>gf", load_conform, function()
		require("conform").format({ async = true, lsp_format = "fallback" })
	end, { desc = "[LSP] Format buffer" })
end
