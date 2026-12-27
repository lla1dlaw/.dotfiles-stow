return function(pack)
	-- Colorscheme (eager so frame 1 renders with the right theme)
	pack.packadd("vscode.nvim")
	require("vscode").setup({
		terminal_colors = false,
	})
	vim.cmd.colorscheme("vscode")

	-- Dashboard (only when starting with no file arguments)
	if vim.fn.argc() == 0 then
		pack.on_event("VimEnter", function()
			pack.packadd("nui.nvim")
			pack.packadd("nvim-web-devicons")
			pack.packadd("ascii.nvim")
			pack.packadd("alpha-nvim")

			local alpha = require("alpha")
			local dashboard = require("alpha.themes.dashboard")
			local ascii = require("ascii")
			vim.api.nvim_set_hl(0, "AlphaHeaderCustom", { fg = "#90e0f0", bold = true })
			dashboard.section.header.opts.hl = "AlphaHeaderCustom"
			dashboard.section.header.val = ascii.get_random("computers", "linux")
			alpha.setup(dashboard.opts)
		end)
	end

	-- Statusline
	pack.on_event("UIEnter", function()
		pack.packadd("nvim-web-devicons")
		pack.packadd("lualine.nvim")
		require("lualine").setup({
			options = { theme = "auto" },
		})
	end)

	-- Indent & chunk guides
	pack.on_event({ "BufReadPre", "BufNewFile" }, function()
		pack.packadd("hlchunk.nvim")
		require("hlchunk").setup({
			chunk = {
				enable = true,
				priority = 0,
				duration = 100,
				delay = 100,
				use_treesitter = false,
			},
			line_num = {
				enable = true,
				use_treesitter = false,
			},
			indent = {
				enable = true,
				use_treesitter = false,
			},
		})
	end)

	-- Inline diagnostics (native virtual_text is disabled in lua/pack/lsp.lua).
	-- Note: tiny-inline-diagnostic expects settings nested inside `options`.
	pack.on_event({ "LspAttach", "DiagnosticChanged" }, function()
		pack.packadd("tiny-inline-diagnostic.nvim")
		require("tiny-inline-diagnostic").setup({
			preset = "modern",
			options = {
				add_messages = { display_count = true },
				multilines = { enabled = true, always_show = true },
				show_source = { enabled = true },
				override_open_float = true,
				severity = {
					vim.diagnostic.severity.ERROR,
					vim.diagnostic.severity.WARN,
					vim.diagnostic.severity.INFO,
					vim.diagnostic.severity.HINT,
				},
			},
		})
	end)

	-- Keymap hints (sorted: buffer-local first, then groups, then alphabetical)
	local function load_which_key()
		pack.packadd("which-key.nvim")
		require("which-key").setup({
			sort = { "local", "order", "group", "alphanum", "mod" },
			spec = {
				{ "<leader>b", group = "Buffer" },
				{ "<leader>c", group = "Code / Crates" },
				{ "<leader>f", group = "Find" },
				{ "<leader>g", group = "Git / Format" },
				{ "<leader>p", group = "Preview" },
				{ "<leader>r", group = "Rust / Rename" },
				{ "<leader>t", group = "Toggle / Typst" },
				{ "<leader>x", group = "Diagnostics" },
			},
		})
	end
	pack.on_event("UIEnter", load_which_key)
	pack.on_key("n", "<leader>?", load_which_key, function()
		require("which-key").show({ global = false })
	end, { desc = "[Palette] Buffer keymaps popup (which-key)" })
end
