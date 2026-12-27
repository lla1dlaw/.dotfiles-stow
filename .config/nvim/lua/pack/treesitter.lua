return function(pack)
	local parsers = {
		"python",
		"c",
		"cpp",
		"bash",
		"java",
		"rust",
		"yaml",
		"toml",
		"html",
		"css",
		"typescript",
		"tsx",
		"typst",
		"lua",
		"markdown",
		"markdown_inline",
	}

	local function load_ts()
		pack.packadd("nvim-treesitter")
		local ts = require("nvim-treesitter")
		ts.setup({})

		-- Install missing parsers asynchronously without blocking startup
		local installed = {}
		for _, p in ipairs(ts.get_installed()) do
			installed[p] = true
		end
		local missing = vim.tbl_filter(function(p)
			return not installed[p]
		end, parsers)
		if #missing > 0 then
			pcall(ts.install, missing)
		end

		-- Use bash parser for zsh files (filetype registered in lua/core/filetype.lua)
		vim.treesitter.language.register("bash", "zsh")
	end

	pack.on_event({ "BufReadPost", "BufNewFile" }, load_ts)
	pack.on_cmd({ "TSUpdate", "TSInstall", "TSUninstall" }, load_ts)

	-- Enable native Neovim Treesitter highlighting & indentation on every supported buffer
	vim.api.nvim_create_autocmd("FileType", {
		group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true }),
		callback = function(ev)
			if pcall(vim.treesitter.start, ev.buf) then
				vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
			end
		end,
	})
end
