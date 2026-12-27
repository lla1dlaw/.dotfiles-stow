return function(pack)
	-- Native Neovim 0.12 LSP config for ridx (Rust Intelligence).
	-- Prefers Cargo.lock as root so workspace members open the workspace index.
	vim.lsp.config("ridx", {
		cmd = { "ridx" },
		filetypes = { "rust" },
		root_dir = function(bufnr, on_dir)
			local root = vim.fs.root(bufnr, "Cargo.lock") or vim.fs.root(bufnr, "Cargo.toml")
			if root then
				on_dir(root)
			end
		end,
		on_attach = function(client, bufnr)
			-- Turn on native inlay hints for Rust buffers by default (toggle anytime with <leader>th)
			if vim.lsp.inlay_hint and client:supports_method("textDocument/inlayHint") then
				vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
			end
		end,
	})
	vim.lsp.enable("ridx")

	vim.api.nvim_create_user_command("RidxIndex", function(opts)
		require("pack.ridx_helpers").reindex(opts.bang)
	end, { bang = true, desc = "Build/refresh ridx index (add ! for --all-features)" })
	vim.api.nvim_create_user_command("RidxStatus", function()
		require("pack.ridx_helpers").status()
	end, { desc = "Show ridx server status" })

	-- In-buffer Rust documentation browser (renders docs.rs & std as navigable Markdown buffers).
	-- Override its default <leader>rd so it never conflicts with :RustLsp renderDiagnostic.
	local docs_loaded = false
	local function load_rust_docs()
		if docs_loaded then
			return
		end
		docs_loaded = true
		pack.packadd("plenary.nvim")
		pack.packadd("telescope.nvim")
		pack.packadd("rust-docs.nvim")
		require("rust-docs").setup({
			picker = "telescope",
			open_mode = "current",
			prompt_version = false,
			keymaps = {
				open = "", -- bound explicitly as <leader>rb in rust/Cargo.toml buffers
				clear_source = "<C-b>",
				open_crate_index = "<C-o>",
				select_version = "<C-e>",
				go_to_doc = "gd",
				follow_link = "<CR>",
				follow_link_split = "<C-s>",
				follow_link_vsplit = "<C-v>",
				section_next = "]]",
				section_prev = "[[",
				open_browser = "gx",
			},
		})
	end

	pack.on_cmd({ "RustDocs" }, load_rust_docs)
	vim.api.nvim_create_user_command("RustCratesSearch", function(opts)
		require("pack.rust_crates").search_and_add(opts.args)
	end, { nargs = "?", desc = "Search crates.io and add crate to project" })
	vim.api.nvim_create_user_command("RustCratesInstalled", function()
		require("pack.rust_crates").installed_crates()
	end, { desc = "Browse installed project crates and view docs" })

	-- Helper for opening rust-docs.nvim cleanly from keymaps
	vim.api.nvim_create_user_command("RustDocsOpen", function()
		load_rust_docs()
		vim.cmd("RustDocs")
	end, { desc = "Browse Rust docs in-buffer (rust-docs.nvim)" })

	-- crates.nvim: live versions, feature flags, hover docs, and completions inside Cargo.toml
	-- Uses Neovim's built-in LSP interface so blink.cmp picks it up with zero extra source config.
	pack.on_event("BufRead", function(ev)
		pack.packadd("crates.nvim")
		require("crates").setup({
			lsp = {
				enabled = true,
				actions = true,
				completion = true,
				hover = true,
			},
			completion = {
				crates = { enabled = true },
			},
			popup = {
				border = "rounded",
				autofocus = true,
			},
		})

		local function attach_crates_keymaps(bufnr)
			local crates = require("crates")
			local map = function(lhs, fn, desc)
				vim.keymap.set("n", lhs, fn, { buffer = bufnr, silent = true, desc = desc })
			end
			map("<leader>cu", crates.upgrade_crate, "[Crates] Upgrade crate")
			map("<leader>cU", crates.upgrade_all_crates, "[Crates] Upgrade all crates")
			map("<leader>cf", crates.show_features_popup, "[Crates] Show features popup")
			map("<leader>cv", crates.show_versions_popup, "[Crates] Show versions popup")
			map("<leader>cd", crates.open_documentation, "[Crates] Open docs.rs")
			map("<leader>cr", crates.open_repository, "[Crates] Open repository")
			map("<leader>ch", crates.open_homepage, "[Crates] Open homepage")
			map("<leader>ra", function()
				require("pack.rust_crates").search_and_add()
			end, "[Crates] Search & add crate (crates.io)")
			map("<leader>ri", function()
				require("pack.rust_crates").installed_crates()
			end, "[Crates] Installed crates & docs")
			map("<leader>rb", function()
				vim.cmd("RustDocsOpen")
			end, "[Rust] Browse docs in-buffer")
		end

		-- Bind on the first Cargo.toml that triggered loading, plus any future ones
		attach_crates_keymaps(ev.buf)
		vim.api.nvim_create_autocmd("BufRead", {
			group = vim.api.nvim_create_augroup("UserCratesKeymaps", { clear = true }),
			pattern = "Cargo.toml",
			callback = function(inner_ev)
				attach_crates_keymaps(inner_ev.buf)
			end,
		})
	end, { pattern = "Cargo.toml" })
end
