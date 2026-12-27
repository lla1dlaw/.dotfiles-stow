local M = {}

local loaded = {}

--- Activate a plugin once via `:packadd` (safe to call repeatedly).
---@param name string
function M.packadd(name)
	if loaded[name] then
		return
	end
	loaded[name] = true
	vim.cmd.packadd(name)
end

--- Run `loader` once when any of `events` fires.
---@param events string|string[]
---@param loader fun(ev: vim.api.keyset.create_autocmd.callback_args)
---@param opts? { pattern?: string|string[], group?: string }
function M.on_event(events, loader, opts)
	opts = opts or {}
	local ran = false
	vim.api.nvim_create_autocmd(events, {
		pattern = opts.pattern,
		once = true,
		callback = function(ev)
			if ran then
				return
			end
			ran = true
			loader(ev)
		end,
	})
end

--- Run `loader` once when any of `filetypes` is opened (or immediately if already open).
---@param filetypes string|string[]
---@param loader fun(ev?: vim.api.keyset.create_autocmd.callback_args)
function M.on_ft(filetypes, loader)
	local fts = type(filetypes) == "table" and filetypes or { filetypes }
	local ran = false
	local function run(ev)
		if ran then
			return
		end
		ran = true
		loader(ev)
	end

	if vim.tbl_contains(fts, vim.bo.filetype) then
		run()
		return
	end

	vim.api.nvim_create_autocmd("FileType", {
		pattern = fts,
		once = true,
		callback = run,
	})
end

--- Register stub user commands that load the real plugin on first invocation, then re-run the command.
---@param cmds string[]
---@param loader fun()
function M.on_cmd(cmds, loader)
	local ran = false
	local function ensure()
		if ran then
			return
		end
		ran = true
		for _, c in ipairs(cmds) do
			pcall(vim.api.nvim_del_user_command, c)
		end
		loader()
	end

	local existing = vim.api.nvim_get_commands({})
	for _, c in ipairs(cmds) do
		if not existing[c] then
			vim.api.nvim_create_user_command(c, function(cmd_opts)
				ensure()
				local parts = { c }
				if cmd_opts.args and cmd_opts.args ~= "" then
					table.insert(parts, cmd_opts.args)
				end
				local prefix = cmd_opts.range > 0 and (cmd_opts.line1 .. "," .. cmd_opts.line2) or ""
				local bang = cmd_opts.bang and "!" or ""
				vim.cmd(prefix .. c .. bang .. (cmd_opts.args ~= "" and (" " .. cmd_opts.args) or ""))
			end, { nargs = "*", bang = true, range = true, desc = "Lazy-load " .. c })
		end
	end
end

--- Bind a keymap that loads the plugin once before invoking `fn` (or re-feeding the key).
--- When `fn` is provided, the keymap stays permanently bound so it keeps working on repeat
--- presses and remains visible in which-key / the keymap palette.
---@param mode string|string[]
---@param lhs string
---@param loader fun()
---@param fn? fun()
---@param opts? vim.keymap.set.Opts
function M.on_key(mode, lhs, loader, fn, opts)
	opts = opts or {}
	local ran = false
	vim.keymap.set(mode, lhs, function()
		if not ran then
			ran = true
			if not fn then
				pcall(vim.keymap.del, mode, lhs)
			end
			loader()
		end
		if fn then
			fn()
		else
			local keys = vim.api.nvim_replace_termcodes(lhs, true, false, true)
			vim.api.nvim_feedkeys(keys, "m", false)
		end
	end, opts)
end

-- Build hooks MUST be registered before the first `vim.pack.add()` call.
-- Every hook guards against missing external tools so a fresh `git clone` never crashes.
vim.api.nvim_create_autocmd("PackChanged", {
	group = vim.api.nvim_create_augroup("UserPackHooks", { clear = true }),
	callback = function(ev)
		local name = ev.data.spec.name
		local kind = ev.data.kind
		local path = ev.data.path
		if kind ~= "install" and kind ~= "update" then
			return
		end

		local function activate()
			if not ev.data.active then
				vim.cmd.packadd(name)
			end
		end

		if name == "nvim-treesitter" then
			activate()
			pcall(vim.cmd, "TSUpdate")
		elseif name == "vim-doge" then
			activate()
			pcall(vim.fn["doge#install"])
		elseif name == "diffbandit.nvim" then
			activate()
			pcall(vim.cmd, "DiffBandit native install")
		elseif name == "typst_previewer" then
			activate()
			if not vim.uv.fs_stat("/home/llaidlaw/Projects/typst_previewer/target/release/typst-previewer") then
				pcall(vim.cmd, "TypstPreviewInstall")
			end
		elseif name == "peek.nvim" then
			if vim.fn.executable("deno") == 1 then
				vim.system({ "deno", "task", "--quiet", "build:fast" }, { cwd = path }, function(res)
					if res.code ~= 0 then
						vim.schedule(function()
							vim.notify("peek.nvim build failed: " .. (res.stderr or ""), vim.log.levels.WARN)
						end)
					end
				end)
			else
				vim.schedule(function()
					vim.notify("peek.nvim: install `deno` to enable the webview Markdown previewer", vim.log.levels.INFO)
				end)
			end
		end
	end,
})

-- All plugins in one native `vim.pack.add()` call.
-- `confirm = false` ensures a fresh `git clone` + `stow` installs automatically without prompts.
-- `load = function() end` prevents eager sourcing so each module below controls exact lazy-loading.
vim.pack.add({
	-- Core libraries & icons
	"https://github.com/nvim-lua/plenary.nvim",
	"https://github.com/nvim-tree/nvim-web-devicons",
	"https://github.com/MunifTanjim/nui.nvim",

	-- UI & theme
	"https://github.com/Mofiqul/vscode.nvim",
	"https://github.com/MaximilianLloyd/ascii.nvim",
	"https://github.com/goolord/alpha-nvim",
	"https://github.com/nvim-lualine/lualine.nvim",
	"https://github.com/shellRaining/hlchunk.nvim",
	"https://github.com/rachartier/tiny-inline-diagnostic.nvim",
	"https://github.com/folke/which-key.nvim",

	-- LSP, Mason & formatting
	"https://github.com/neovim/nvim-lspconfig",
	"https://github.com/mason-org/mason.nvim",
	"https://github.com/mason-org/mason-lspconfig.nvim",
	"https://github.com/WhoIsSethDaniel/mason-tool-installer.nvim",
	"https://github.com/stevearc/conform.nvim",
	"https://github.com/pmizio/typescript-tools.nvim",

	-- Completion & autopairs
	{ src = "https://github.com/saghen/blink.cmp", version = vim.version.range("1.*") },
	"https://github.com/rafamadriz/friendly-snippets",
	{ src = "https://github.com/altermo/ultimate-autopair.nvim", version = "v0.6" },

	-- Treesitter
	{ src = "https://github.com/nvim-treesitter/nvim-treesitter", version = "main" },

	-- Rust (ridx LSP; rustaceanvim removed)
	{ src = "https://github.com/saecki/crates.nvim", version = "stable" },
	"https://github.com/jugarpeupv/rust-docs.nvim",

	-- Editor & git workflow
	"https://github.com/stevearc/oil.nvim",
	{ src = "https://github.com/nvim-telescope/telescope.nvim", version = "v0.2.0" },
	"https://github.com/nvim-telescope/telescope-ui-select.nvim",
	{ src = "https://github.com/akinsho/toggleterm.nvim", version = vim.version.range("*") },
	"https://github.com/CoreyKaylor/diffbandit.nvim",
	"https://github.com/NeogitOrg/neogit",
	"https://github.com/kkoomen/vim-doge",
	"https://github.com/mfussenegger/nvim-ansible",
	"https://github.com/kaarmu/typst.vim",

	-- OmniPreview & lazy-loaded previewer fleet
	"https://github.com/sylvanfranklin/omni-preview.nvim",
	"https://github.com/lla1dlaw/typst_previewer",
	"https://github.com/chomosuke/typst-preview.nvim",
	"https://github.com/MeanderingProgrammer/render-markdown.nvim",
	"https://github.com/techwizrd/render-latex.nvim",
	"https://github.com/brianhuster/live-preview.nvim",
	"https://github.com/toppair/peek.nvim",
	"https://github.com/hat0uma/csvview.nvim",
	"https://github.com/laytan/cloak.nvim",
}, {
	confirm = false,
	load = function() end,
})

-- Convenience commands for managing native vim.pack packages
vim.api.nvim_create_user_command("PackUpdate", function()
	vim.pack.update()
end, { desc = "Update all vim.pack plugins" })

vim.api.nvim_create_user_command("PackClean", function()
	local active = {}
	for _, p in ipairs(vim.pack.get()) do
		if p.active then
			active[p.spec.name] = true
		end
	end
	local unused = {}
	for _, p in ipairs(vim.pack.get()) do
		if not active[p.spec.name] then
			table.insert(unused, p.spec.name)
		end
	end
	if #unused == 0 then
		vim.notify("No unused vim.pack plugins found.", vim.log.levels.INFO)
		return
	end
	vim.pack.del(unused)
end, { desc = "Delete unused vim.pack plugins from disk" })

-- Load module specs (order matters: UI theme first, then core IDE modules)
require("pack.ui")(M)
require("pack.treesitter")(M)
require("pack.lsp")(M)
require("pack.rust")(M)
require("pack.completion")(M)
require("pack.editor")(M)
require("pack.previews")(M)

return M
