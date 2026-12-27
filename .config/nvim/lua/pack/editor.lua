return function(pack)
	-- File explorer: oil.nvim (replaces netrw when opening directories or via `<leader>-`)
	local oil_loaded = false
	local function load_oil()
		if oil_loaded then
			return
		end
		oil_loaded = true
		pack.packadd("nvim-web-devicons")
		pack.packadd("oil.nvim")
		require("oil").setup({
			delete_to_trash = true,
			default_file_explorer = true,
			columns = { "icon", "size" },
			keymaps = {
				["<CR>"] = "actions.select",
				["-"] = "actions.parent",
				["_"] = "actions.open_cwd",
			},
			view_options = {
				show_hidden = true,
				is_always_hidden = function(name, _)
					return name == "." or name == ".."
				end,
			},
		})
	end

	-- Eagerly replace netrw only when Neovim was launched on a directory
	if vim.fn.argc() > 0 and vim.fn.isdirectory(vim.fn.argv(0) --[[@as string]]) == 1 then
		load_oil()
	else
		pack.on_cmd({ "Oil" }, load_oil)
	end
	pack.on_key("n", "<leader>-", load_oil, function()
		vim.cmd("Oil")
	end, { desc = "[Find] Open parent directory (Oil)" })

	-- Telescope + ui-select (fully lazy-loaded)
	local telescope_loaded = false
	local function load_telescope()
		if telescope_loaded then
			return
		end
		telescope_loaded = true
		pack.packadd("plenary.nvim")
		pack.packadd("telescope.nvim")
		pack.packadd("telescope-ui-select.nvim")
		require("telescope").setup({
			extensions = {
				["ui-select"] = {
					require("telescope.themes").get_dropdown({}),
				},
			},
		})
		require("telescope").load_extension("ui-select")
	end

	pack.on_cmd({ "Telescope" }, load_telescope)
	pack.on_key("n", "<leader>ff", load_telescope, function()
		require("telescope.builtin").find_files()
	end, { desc = "[Find] Files" })
	pack.on_key("n", "<leader>fg", load_telescope, function()
		require("telescope.builtin").live_grep()
	end, { desc = "[Find] Live grep" })
	pack.on_key("n", "<leader>fi", load_telescope, function()
		require("telescope.builtin").find_files({
			cwd = vim.fn.stdpath("config"),
			prompt_title = "Neovim Config Files",
			hidden = false,
		})
	end, { desc = "[Find] Neovim config files" })
	pack.on_key("n", "<leader>fb", load_telescope, function()
		require("telescope.builtin").buffers()
	end, { desc = "[Find] Buffers" })
	pack.on_key("n", "<leader>fr", load_telescope, function()
		require("telescope.builtin").oldfiles()
	end, { desc = "[Find] Recent files" })
	pack.on_key("n", "<leader>fw", load_telescope, function()
		require("telescope.builtin").grep_string()
	end, { desc = "[Find] Grep word under cursor" })
	pack.on_key("n", "<leader>fd", load_telescope, function()
		require("telescope.builtin").diagnostics({ sort_by = "severity" })
	end, { desc = "[Find] Diagnostics (severity sorted)" })
	pack.on_key("n", "<leader>fs", load_telescope, function()
		require("telescope.builtin").lsp_document_symbols()
	end, { desc = "[Find] Document symbols" })
	pack.on_key("n", "<leader>fS", load_telescope, function()
		require("telescope.builtin").lsp_dynamic_workspace_symbols()
	end, { desc = "[Find] Workspace symbols" })
	pack.on_key("n", "<leader>/", load_telescope, function()
		require("telescope.builtin").current_buffer_fuzzy_find()
	end, { desc = "[Find] Fuzzy search current buffer" })

	-- Keymap & Command Palette (active keymaps + user commands, 0 ms startup)
	pack.on_key("n", "<leader>fk", load_telescope, function()
		require("pack.palette").keymaps()
	end, { desc = "[Palette] Find active keymaps" })
	pack.on_key("n", "<leader>fc", load_telescope, function()
		require("pack.palette").commands()
	end, { desc = "[Palette] Find active commands" })
	pack.on_key("n", "<leader><leader>", load_telescope, function()
		require("pack.palette").palette()
	end, { desc = "[Palette] Keymap & command palette" })
	vim.api.nvim_create_user_command("Keymaps", function()
		require("pack.palette").keymaps()
	end, { desc = "Fuzzy search active keymaps" })
	vim.api.nvim_create_user_command("Commands", function()
		require("pack.palette").commands()
	end, { desc = "Fuzzy search active commands" })
	vim.api.nvim_create_user_command("Palette", function()
		require("pack.palette").palette()
	end, { desc = "Open keymap & command palette" })

	-- Terminal: toggleterm.nvim (fixed <C-j> direction, removed undefined <leader>G)
	local term_loaded = false
	local function load_term()
		if term_loaded then
			return
		end
		term_loaded = true
		pack.packadd("toggleterm.nvim")
		require("toggleterm").setup({
			direction = "horizontal",
			open_mapping = [[<C-t>]],
			hide_numbers = true,
			border = "rounded",
		})
	end

	pack.on_cmd({
		"ToggleTerm",
		"TermExec",
		"ToggleTermSendCurrentLine",
		"ToggleTermSendVisualLines",
		"ToggleTermSendVisualSelection",
		"ToggleTermOpenAll",
		"ToggleTermCloseAll",
		"ToggleTermToggleAll",
	}, load_term)
	pack.on_key("n", [[<C-t>]], load_term, function()
		vim.cmd("ToggleTerm")
	end, { desc = "[Term] Toggle terminal" })
	pack.on_key("n", [[<C-\>]], load_term, function()
		vim.cmd("ToggleTerm")
	end, { desc = "[Term] Toggle terminal" })
	pack.on_key("n", "<M-=>", load_term, function()
		vim.cmd("ToggleTerm direction=float")
	end, { desc = "[Term] Toggle floating terminal" })
	pack.on_key("n", "<M-->", load_term, function()
		vim.cmd("ToggleTerm direction=horizontal")
	end, { desc = "[Term] Toggle horizontal terminal" })

	vim.keymap.set("t", "<Esc>", [[<C-\><C-n>]], { desc = "[Term] Escape terminal mode" })
	vim.keymap.set("t", "<C-h>", [[<Cmd>wincmd h<CR>]], { desc = "[Term] Focus left window" })
	vim.keymap.set("t", "<C-j>", [[<Cmd>wincmd j<CR>]], { desc = "[Term] Focus lower window" })
	vim.keymap.set("t", "<C-k>", [[<Cmd>wincmd k<CR>]], { desc = "[Term] Focus upper window" })
	vim.keymap.set("t", "<C-l>", [[<Cmd>wincmd l<CR>]], { desc = "[Term] Focus right window" })

	-- Git: diffbandit.nvim & neogit
	local diffbandit_loaded = false
	local function load_diffbandit()
		if diffbandit_loaded then
			return
		end
		diffbandit_loaded = true
		pack.packadd("diffbandit.nvim")
		require("diffbandit").setup({})
	end
	pack.on_cmd({
		"DiffBandit",
		"DiffBanditBuffers",
		"DiffBanditFromDiff",
		"DiffBanditOrig",
		"DiffBanditFolderDiff",
		"DiffBanditGit",
		"DiffBanditGitCurrent",
		"DiffBanditCommitPanel",
		"DiffBanditGitMenu",
		"DiffBanditGitLog",
		"DiffBanditGitBranches",
		"DiffBanditGitStashes",
		"DiffBanditGitRebase",
		"DiffBanditGitReflog",
		"DiffBanditJjOps",
		"DiffBanditGitCommit",
		"DiffBanditGitCompare",
		"DiffBanditGitCheckout",
		"DiffBanditMerge",
		"DiffBanditLaunch",
		"DiffBanditInstallNative",
		"DiffBanditNativeStatus",
	}, load_diffbandit)

	local neogit_loaded = false
	local function load_neogit()
		if neogit_loaded then
			return
		end
		neogit_loaded = true
		pack.packadd("plenary.nvim")
		load_diffbandit()
		pack.packadd("neogit")
		require("neogit").setup({})
	end
	pack.on_cmd({ "Neogit" }, load_neogit)
	pack.on_key("n", "<leader>gg", load_neogit, function()
		vim.cmd("Neogit")
	end, { desc = "[Git] Open Neogit UI" })

	-- Docstring generator
	pack.on_cmd({ "DogeGenerate", "DogeCreateDocStandard" }, function()
		pack.packadd("vim-doge")
	end)

	-- Ansible filetype detection (must be active before opening YAML playbooks)
	pack.packadd("nvim-ansible")

	-- Typst syntax/ftplugin
	pack.on_ft("typst", function()
		pack.packadd("typst.vim")
	end)

	-- TypeScript/JavaScript LSP enhancement (lazy-loaded only on JS/TS buffers)
	pack.on_ft({ "javascript", "javascriptreact", "typescript", "typescriptreact" }, function()
		pack.packadd("plenary.nvim")
		pack.packadd("nvim-lspconfig")
		pack.packadd("typescript-tools.nvim")
		require("typescript-tools").setup({
			settings = {
				jsx_close_tag = {
					enable = true,
					filetypes = { "javascriptreact", "typescriptreact" },
				},
			},
		})
	end)
end
