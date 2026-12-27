return function(pack)
	-- Completion: blink.cmp (uses built-in nerd font icons; no lspkind.nvim needed)
	pack.on_event({ "InsertEnter", "CmdlineEnter" }, function()
		pack.packadd("friendly-snippets")
		pack.packadd("blink.cmp")

		require("blink.cmp").setup({
			appearance = {
				use_nvim_cmp_as_default = false,
				nerd_font_variant = "mono",
			},

			cmdline = {
				enabled = true,
				keymap = {
					preset = "cmdline",
					["<Tab>"] = { "show_and_insert", "select_next", "fallback" },
					["<S-Tab>"] = { "show_and_insert", "select_prev", "fallback" },
					["<CR>"] = { "accept_and_enter", "fallback" },
				},
				completion = {
					menu = { auto_show = true },
					list = {
						selection = {
							preselect = false,
							auto_insert = true,
						},
					},
					ghost_text = { enabled = true },
				},
				sources = function()
					local cmdtype = vim.fn.getcmdtype()
					if cmdtype == "/" or cmdtype == "?" then
						return { "buffer" }
					end
					if cmdtype == ":" then
						return { "cmdline", "path" }
					end
					return {}
				end,
			},

			-- Relevance-sorted fuzzy matching (Rust SIMD matcher + frecency + proximity)
			fuzzy = {
				implementation = "prefer_rust_with_warning",
				use_proximity = true,
				frecency = { enabled = true },
				sorts = {
					"exact", -- exact matches always beat partial matches
					"score", -- fuzzy score + frecency + proximity
					"sort_text", -- LSP server's own relevance order
					"label", -- deterministic tie-break
				},
			},

			completion = {
				accept = { auto_brackets = { enabled = true } },
				trigger = {
					show_on_keyword = true,
					show_on_trigger_character = true,
					show_on_insert_on_trigger_character = true,
				},
				documentation = {
					auto_show = true,
					treesitter_highlighting = true,
					window = { border = "rounded" },
				},
				list = {
					selection = {
						preselect = function(ctx)
							return ctx.mode ~= "cmdline"
						end,
						auto_insert = function(ctx)
							return ctx.mode == "cmdline"
						end,
					},
				},
				menu = {
					border = "rounded",
					cmdline_position = function()
						if vim.g.ui_cmdline_pos ~= nil then
							local pos = vim.g.ui_cmdline_pos
							return { pos[1] - 1, pos[2] }
						end
						local height = (vim.o.cmdheight == 0) and 1 or vim.o.cmdheight
						return { vim.o.lines - height, 0 }
					end,
					draw = {
						columns = {
							{ "kind_icon", "label", gap = 1 },
							{ "kind" },
						},
					},
				},
			},

			keymap = {
				["<C-space>"] = { "show", "show_documentation", "hide_documentation" },
				["<C-e>"] = { "hide", "fallback" },
				["<TAB>"] = { "accept", "fallback" },
				["<Up>"] = { "select_prev", "fallback" },
				["<Down>"] = { "select_next", "fallback" },
				["<C-p>"] = { "select_prev", "fallback" },
				["<C-n>"] = { "select_next", "fallback" },
				["<C-up>"] = { "scroll_documentation_up", "fallback" },
				["<C-down>"] = { "scroll_documentation_down", "fallback" },
			},

			signature = {
				enabled = true,
				window = { border = "rounded" },
				trigger = {
					enabled = true,
					show_on_insert_on_trigger_character = true,
				},
			},

			sources = {
				default = { "lsp", "path", "snippets" },
				providers = {
					lsp = { score_offset = 4 },
					path = { min_keyword_length = 0, score_offset = 3 },
					snippets = { min_keyword_length = 0, score_offset = 1 },
					buffer = { min_keyword_length = 0, max_items = 5, score_offset = -3 },
				},
			},
		})
	end)

	-- Autopairs
	pack.on_event({ "InsertEnter", "CmdlineEnter" }, function()
		pack.packadd("ultimate-autopair.nvim")
		require("ultimate-autopair").setup({
			{
				"$",
				"$",
				space = true,
				ft = { "typst" },
			},
		})
	end)
end
