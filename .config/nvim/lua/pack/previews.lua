return function(pack)
	local LOCAL_TYPST_PREVIEWER = "/home/llaidlaw/Projects/typst_previewer/target/release/typst-previewer"

	local initialized = {}
	local function ensure(name, setup_fn)
		if initialized[name] then
			return
		end
		initialized[name] = true
		pack.packadd(name)
		if setup_fn then
			setup_fn()
		end
	end

	local function load_typst_previewer()
		ensure("typst_previewer", function()
			local opts = {
				keymaps = {
					toggle = "<leader>tp",
					open = "<leader>to",
					close = "<leader>tc",
				},
			}
			-- Only override binary_path when the local dev build actually exists;
			-- on fresh clones elsewhere it falls back to `:TypstPreviewInstall`.
			if vim.uv.fs_stat(LOCAL_TYPST_PREVIEWER) then
				opts.binary_path = LOCAL_TYPST_PREVIEWER
			end
			require("typst_previewer").setup(opts)
		end)
	end

	local function load_typst_preview_web()
		ensure("typst-preview.nvim", function()
			require("typst-preview").setup({})
		end)
	end

	local function load_csvview()
		ensure("csvview.nvim", function()
			require("csvview").setup({
				parser = { comments = { "#", "//" } },
				view = { display_mode = "border" },
				keymaps = {
					textobject_field_inner = { "if", mode = { "o", "x" } },
					textobject_field_outer = { "af", mode = { "o", "x" } },
					jump_next_field_end = { "<Tab>", mode = { "n", "v" } },
					jump_prev_field_end = { "<S-Tab>", mode = { "n", "v" } },
					jump_next_row = { "<Enter>", mode = { "n", "v" } },
					jump_prev_row = { "<S-Enter>", mode = { "n", "v" } },
				},
			})
		end)
	end

	local function load_render_markdown()
		ensure("render-markdown.nvim", function()
			pack.packadd("nvim-web-devicons")
			require("render-markdown").setup({})
		end)
	end

	local function load_render_latex()
		ensure("render-latex.nvim", function()
			require("render_latex").setup({
				integrations = {
					jupynvim = { enabled = true },
				},
			})
		end)
	end

	local function load_live_preview()
		ensure("live-preview.nvim", function()
			require("livepreview.config").set({})
		end)
	end

	local function load_peek()
		ensure("peek.nvim", function()
			require("peek").setup({})
		end)
	end

	local function load_cloak()
		ensure("cloak.nvim", function()
			require("cloak").setup({})
		end)
	end

	-- Cross-platform native opener (xdg-open / open / explorer.exe / wslview)
	local function system_open()
		local file = vim.fn.expand("%:p")
		if file == "" then
			vim.notify("No file to preview.", vim.log.levels.WARN)
			return
		end
		local _, err = vim.ui.open(file)
		if err then
			vim.notify("Could not open " .. file .. ": " .. err, vim.log.levels.WARN)
		end
	end

	-- Check filetype OR extension helper
	local function is_ft(fts)
		return function()
			local ft = vim.bo.filetype
			local ext = vim.fn.expand("%:e"):lower()
			return vim.tbl_contains(fts, ft) or vim.tbl_contains(fts, ext)
		end
	end

	-- OmniPreview controls the full lazy-loaded previewer fleet.
	-- Using Lua functions for both `start` and `stop` avoids omni-preview's string stop bug
	-- and ensures zero previewers load until actually triggered.
	local omni_loaded = false
	local function load_omni()
		if omni_loaded then
			return
		end
		omni_loaded = true
		pack.packadd("omni-preview.nvim")
		require("omni-preview").setup({})

		local previews = {
			-- Typst: local native GPU previewer + zero-config browser fallback
			{
				name = "typst-previewer (GPU)",
				trig = "typst",
				start = function()
					load_typst_previewer()
					require("typst_previewer").open()
				end,
				stop = function()
					load_typst_previewer()
					require("typst_previewer").close()
				end,
			},
			{
				name = "typst-preview (browser)",
				trig = "typst",
				start = function()
					load_typst_preview_web()
					-- Re-register typst-preview.nvim commands in case typst_previewer overwrote them
					require("typst-preview.commands").create_commands()
					vim.cmd("TypstPreview")
				end,
				stop = function()
					load_typst_preview_web()
					require("typst-preview.commands").create_commands()
					vim.cmd("TypstPreviewStop")
				end,
			},

			-- Markdown: in-editor pure Lua, LaTeX math, live HTTP (zero deps), and Deno webview
			{
				name = "render-markdown (in-editor)",
				trig = "markdown",
				start = function()
					load_render_markdown()
					vim.cmd("RenderMarkdown enable")
				end,
				stop = function()
					load_render_markdown()
					vim.cmd("RenderMarkdown disable")
				end,
			},
			{
				name = "render-latex (in-editor)",
				trig = "markdown",
				start = function()
					load_render_latex()
					require("render_latex").enable()
				end,
				stop = function()
					load_render_latex()
					require("render_latex").disable()
				end,
			},
			{
				name = "live-preview (HTTP, zero deps)",
				trig = is_ft({ "markdown", "html", "svg", "asciidoc", "adoc" }),
				start = function()
					load_live_preview()
					vim.cmd("LivePreview start")
				end,
				stop = function()
					load_live_preview()
					vim.cmd("LivePreview close")
				end,
			},
			{
				name = "peek (webview, needs deno)",
				trig = "markdown",
				start = function()
					if vim.fn.executable("deno") ~= 1 then
						vim.notify("peek.nvim requires `deno`; try render-markdown or live-preview instead.", vim.log.levels.WARN)
						return
					end
					load_peek()
					require("peek").open()
				end,
				stop = function()
					if initialized["peek.nvim"] then
						require("peek").close()
					end
				end,
			},

			-- CSV / TSV tables (pure Lua, works everywhere)
			{
				name = "csvview (table)",
				trig = is_ft({ "csv", "tsv" }),
				start = function()
					load_csvview()
					vim.cmd("CsvViewEnable")
				end,
				stop = function()
					load_csvview()
					vim.cmd("CsvViewDisable")
				end,
			},

			-- Environment / secret files
			{
				name = "cloak (hide secrets)",
				trig = function()
					local name = vim.fn.expand("%:t")
					return name:match("^%.env") ~= nil or name:match("%.env$") ~= nil
				end,
				start = function()
					load_cloak()
					require("cloak").enable()
				end,
				stop = function()
					load_cloak()
					require("cloak").disable()
				end,
			},

			-- Native system open fallback for binaries, media, PDFs, images, HTML
			{
				name = "system open",
				trig = is_ft({
					"pdf", "svg", "png", "jpg", "jpeg", "gif", "webp", "bmp", "tif", "tiff", "ico",
					"html", "mp4", "mov", "avi", "mkv", "webm", "flv", "wmv", "3gp", "mpeg", "mpg", "m4v", "ogv",
					"mp3", "wav", "flac", "ogg", "m4a",
				}),
				start = system_open,
				stop = function()
					vim.notify("Close the external viewer window to stop system preview.", vim.log.levels.INFO)
				end,
			},
		}

		require("omni-preview").previews = previews
	end

	-- OmniPreview entrypoint
	pack.on_cmd({ "OmniPreview" }, load_omni)
	pack.on_key("n", "<leader>po", load_omni, function()
		vim.cmd("OmniPreview start")
	end, { desc = "[Preview] Start preview (OmniPreview)" })
	pack.on_key("n", "<leader>pc", load_omni, function()
		vim.cmd("OmniPreview stop")
	end, { desc = "[Preview] Stop preview (OmniPreview)" })

	-- Direct filetype & command conveniences preserved from original config
	pack.on_ft({ "csv", "tsv" }, function()
		load_csvview()
		vim.cmd("CsvViewEnable")
	end)
	pack.on_cmd({ "CsvViewEnable", "CsvViewDisable", "CsvViewToggle" }, load_csvview)
	pack.on_cmd({ "LivePreview" }, load_live_preview)
	pack.on_ft("markdown", load_render_latex)
	pack.on_ft("typst", load_typst_previewer)
end
