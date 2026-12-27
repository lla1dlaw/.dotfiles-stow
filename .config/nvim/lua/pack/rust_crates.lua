local M = {}

local USER_AGENT = "neovim-rust-crates (https://github.com/rust-lang/crates.io)"

local function fmt_downloads(n)
	if not n then
		return "n/a"
	elseif n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

local function cargo_root()
	return vim.fs.root(vim.api.nvim_buf_get_name(0), "Cargo.toml") or vim.fs.root(vim.uv.cwd() or ".", "Cargo.toml")
end

local function run_cargo(args, cwd, label, on_done)
	vim.notify(label .. "...", vim.log.levels.INFO, { title = "Cargo" })
	vim.system(vim.list_extend({ "cargo" }, args), { cwd = cwd, text = true }, function(res)
		vim.schedule(function()
			if res.code == 0 then
				vim.notify(label .. " done", vim.log.levels.INFO, { title = "Cargo" })
				vim.cmd("checktime")
				if on_done then
					on_done(res)
				end
			else
				local msg = (res.stderr and res.stderr ~= "") and res.stderr or (res.stdout or "unknown error")
				vim.notify(label .. " failed:\n" .. vim.trim(msg), vim.log.levels.ERROR, { title = "Cargo" })
			end
		end)
	end)
end

local function open_url(url)
	if not url or url == "" then
		vim.notify("No URL available for this crate.", vim.log.levels.WARN, { title = "Cargo" })
		return
	end
	local _, err = vim.ui.open(url)
	if err then
		vim.notify("Failed to open " .. url .. ": " .. err, vim.log.levels.WARN, { title = "Cargo" })
	end
end

local function ensure_telescope()
	if not package.loaded["telescope"] then
		vim.cmd.packadd("plenary.nvim")
		vim.cmd.packadd("telescope.nvim")
		vim.cmd.packadd("telescope-ui-select.nvim")
		require("telescope").setup({
			extensions = {
				["ui-select"] = {
					require("telescope.themes").get_dropdown({}),
				},
			},
		})
		require("telescope").load_extension("ui-select")
	end
end

local function render_markdown_preview(self, lines)
	vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
	vim.bo[self.state.bufnr].filetype = "markdown"
	vim.wo[self.state.winid].wrap = true
	vim.wo[self.state.winid].linebreak = true
end

--- Search crates.io and install crates (regular, dev, or with features) via Telescope.
---@param initial_query? string
function M.search_and_add(initial_query)
	local root = cargo_root()
	if not root then
		vim.notify("No Cargo.toml found in current project.", vim.log.levels.WARN, { title = "Cargo" })
		return
	end
	if vim.fn.executable("curl") ~= 1 then
		vim.notify("`curl` is required to search crates.io.", vim.log.levels.ERROR, { title = "Cargo" })
		return
	end

	local function do_search(query)
		query = vim.trim(query or "")
		if query == "" then
			return
		end
		vim.notify("Searching crates.io for '" .. query .. "'...", vim.log.levels.INFO, { title = "crates.io" })
		local url = "https://crates.io/api/v1/crates?q="
			.. vim.uri_encode(query)
			.. "&per_page=25"

		vim.system({ "curl", "-sS", "-m", "15", "-H", "User-Agent: " .. USER_AGENT, url }, { text = true }, function(res)
			vim.schedule(function()
				if res.code ~= 0 then
					vim.notify("crates.io search failed: " .. vim.trim(res.stderr or ""), vim.log.levels.ERROR, { title = "crates.io" })
					return
				end
				local ok, data = pcall(vim.json.decode, res.stdout or "")
				if not ok or not data or not data.crates or #data.crates == 0 then
					vim.notify("No crates found for '" .. query .. "'.", vim.log.levels.WARN, { title = "crates.io" })
					return
				end

				ensure_telescope()
				local pickers = require("telescope.pickers")
				local finders = require("telescope.finders")
				local conf = require("telescope.config").values
				local actions = require("telescope.actions")
				local action_state = require("telescope.actions.state")
				local previewers = require("telescope.previewers")

				pickers
					.new({}, {
						prompt_title = "crates.io — " .. query .. "  [<CR> add | <C-y> dev | <C-f> features | <C-o> docs | <C-s> search]",
						finder = finders.new_table({
							results = data.crates,
							entry_maker = function(c)
								local ver = c.default_version or c.max_stable_version or c.newest_version or "?"
								local dl = fmt_downloads(c.downloads)
								local desc = (c.description or ""):gsub("\n", " ")
								local display = string.format("%-24s  v%-10s  %6s dl  %s", c.name, ver, dl, desc)
								return {
									value = c,
									display = display,
									ordinal = c.name .. " " .. desc,
								}
							end,
						}),
						sorter = conf.generic_sorter({}),
						previewer = previewers.new_buffer_previewer({
							title = "Crate Details",
							define_preview = function(self, entry)
								local c = entry.value
								local ver = c.default_version or c.max_stable_version or c.newest_version or "?"
								local docs_url = (c.documentation and c.documentation ~= "") and c.documentation
									or ("https://docs.rs/" .. c.name .. "/" .. ver)
								local lines = {
									"# " .. c.name .. " `v" .. ver .. "`",
									"",
									(c.description and c.description ~= "") and c.description or "*No description provided.*",
									"",
									"---",
									"",
									"- **Downloads:** " .. fmt_downloads(c.downloads) .. " total (" .. fmt_downloads(c.recent_downloads) .. " recent)",
									"- **Docs:** " .. docs_url,
									"- **Repository:** " .. (c.repository or "n/a"),
									"- **Homepage:** " .. (c.homepage or "n/a"),
									"",
									"```sh",
									"cargo add " .. c.name,
									"```",
									"",
									"**Actions**",
									"- `<CR>`  Add dependency",
									"- `<C-y>` Add dev-dependency",
									"- `<C-f>` Add with features prompt",
									"- `<C-o>` Open docs.rs in browser",
									"- `<C-g>` Open repository in browser",
									"- `<C-s>` New crates.io search",
								}
								render_markdown_preview(self, lines)
							end,
						}),
						attach_mappings = function(prompt_bufnr, map)
							local function selected()
								local e = action_state.get_selected_entry()
								return e and e.value
							end

							actions.select_default:replace(function()
								local c = selected()
								actions.close(prompt_bufnr)
								if c then
									run_cargo({ "add", c.name }, root, "cargo add " .. c.name)
								end
							end)

							map({ "i", "n" }, "<C-y>", function()
								local c = selected()
								actions.close(prompt_bufnr)
								if c then
									run_cargo({ "add", "--dev", c.name }, root, "cargo add --dev " .. c.name)
								end
							end)

							map({ "i", "n" }, "<C-f>", function()
								local c = selected()
								actions.close(prompt_bufnr)
								if not c then
									return
								end
								vim.ui.input({ prompt = "Features for " .. c.name .. " (comma-separated): " }, function(feats)
									if feats == nil then
										return
									end
									local args = { "add", c.name }
									feats = vim.trim(feats)
									if feats ~= "" then
										vim.list_extend(args, { "--features", feats })
									end
									run_cargo(args, root, "cargo " .. table.concat(args, " "))
								end)
							end)

							map({ "i", "n" }, "<C-o>", function()
								local c = selected()
								if c then
									local ver = c.default_version or c.max_stable_version or ""
									local docs_url = (c.documentation and c.documentation ~= "") and c.documentation
										or ("https://docs.rs/" .. c.name .. (ver ~= "" and ("/" .. ver) or ""))
									open_url(docs_url)
								end
							end)

							map({ "i", "n" }, "<C-g>", function()
								local c = selected()
								if c and c.repository then
									open_url(c.repository)
								end
							end)

							map({ "i", "n" }, "<C-s>", function()
								actions.close(prompt_bufnr)
								M.search_and_add()
							end)

							return true
						end,
					})
					:find()
			end)
		end)
	end

	if initial_query and vim.trim(initial_query) ~= "" then
		do_search(initial_query)
	else
		vim.ui.input({ prompt = "Search crates.io: " }, do_search)
	end
end

--- Browse installed project crates, open local/online docs, build offline docs, or remove crates.
function M.installed_crates()
	local root = cargo_root()
	if not root then
		vim.notify("No Cargo.toml found in current project.", vim.log.levels.WARN, { title = "Cargo" })
		return
	end

	vim.notify("Loading project dependencies...", vim.log.levels.INFO, { title = "Cargo" })
	vim.system({ "cargo", "metadata", "--format-version", "1", "--no-deps" }, { cwd = root, text = true }, function(res)
		if res.code ~= 0 then
			vim.schedule(function()
				vim.notify("cargo metadata failed:\n" .. vim.trim(res.stderr or ""), vim.log.levels.ERROR, { title = "Cargo" })
			end)
			return
		end

		local ok, meta = pcall(vim.json.decode, res.stdout or "")
		if not ok or not meta or not meta.packages then
			vim.schedule(function()
				vim.notify("Failed to parse cargo metadata.", vim.log.levels.ERROR, { title = "Cargo" })
			end)
			return
		end

		-- Collect direct dependencies across workspace members
		local seen = {}
		local items = {}
		local target_dir = meta.target_directory or (root .. "/target")
		for _, pkg in ipairs(meta.packages) do
			for _, dep in ipairs(pkg.dependencies or {}) do
				local kind = dep.kind or "normal"
				local key = dep.name .. "::" .. kind
				if not seen[key] then
					seen[key] = true
					local doc_slug = dep.name:gsub("-", "_")
					local local_doc = target_dir .. "/doc/" .. doc_slug .. "/index.html"
					table.insert(items, {
						name = dep.name,
						req = dep.req or "*",
						kind = kind,
						features = dep.features or {},
						optional = dep.optional or false,
						local_doc = local_doc,
						has_local = vim.uv.fs_stat(local_doc) ~= nil,
						docs_url = "https://docs.rs/" .. dep.name,
						owner = pkg.name,
					})
				end
			end
		end

		table.sort(items, function(a, b)
			if a.kind ~= b.kind then
				return a.kind < b.kind
			end
			return a.name < b.name
		end)

		vim.schedule(function()
			if #items == 0 then
				vim.notify("No dependencies declared in Cargo.toml.", vim.log.levels.INFO, { title = "Cargo" })
				return
			end

			ensure_telescope()
			local pickers = require("telescope.pickers")
			local finders = require("telescope.finders")
			local conf = require("telescope.config").values
			local actions = require("telescope.actions")
			local action_state = require("telescope.actions.state")
			local previewers = require("telescope.previewers")

			pickers
				.new({}, {
					prompt_title = "Installed Crates  [<CR> docs | <C-b> build offline | <C-o> docs.rs | <C-x> remove]",
					finder = finders.new_table({
						results = items,
						entry_maker = function(d)
							local badge = d.has_local and "[local] " or "[online]"
							local display = string.format("%-24s  %-10s  %-6s  %s", d.name, d.req, d.kind, badge)
							return {
								value = d,
								display = display,
								ordinal = d.name .. " " .. d.kind,
							}
						end,
					}),
					sorter = conf.generic_sorter({}),
					previewer = previewers.new_buffer_previewer({
						title = "Dependency Details",
						define_preview = function(self, entry)
							local d = entry.value
							local feats = #d.features > 0 and table.concat(d.features, ", ") or "(default)"
							local lines = {
								"# " .. d.name .. " `" .. d.req .. "`",
								"",
								"- **Kind:** " .. d.kind .. (d.optional and " (optional)" or ""),
								"- **Package:** " .. d.owner,
								"- **Features:** " .. feats,
								"- **Local docs:** " .. (d.has_local and ("ready (`" .. d.local_doc .. "`)") or "not built yet"),
								"- **docs.rs:** " .. d.docs_url,
								"",
								"**Actions**",
								"- `<CR>`  Open local docs if built, otherwise docs.rs",
								"- `<C-b>` Build & open offline docs (`cargo doc -p " .. d.name .. " --no-deps --open`)",
								"- `<C-o>` Open docs.rs in browser",
								"- `<C-x>` Remove crate (`cargo remove " .. d.name .. "`)",
							}
							render_markdown_preview(self, lines)
						end,
					}),
					attach_mappings = function(prompt_bufnr, map)
						local function selected()
							local e = action_state.get_selected_entry()
							return e and e.value
						end

						actions.select_default:replace(function()
							local d = selected()
							actions.close(prompt_bufnr)
							if not d then
								return
							end
							if d.has_local then
								open_url(d.local_doc)
							else
								open_url(d.docs_url)
							end
						end)

						map({ "i", "n" }, "<C-o>", function()
							local d = selected()
							if d then
								open_url(d.docs_url)
							end
						end)

						map({ "i", "n" }, "<C-b>", function()
							local d = selected()
							actions.close(prompt_bufnr)
							if d then
								run_cargo(
									{ "doc", "--package", d.name, "--no-deps", "--open" },
									root,
									"cargo doc " .. d.name
								)
							end
						end)

						map({ "i", "n" }, "<C-x>", function()
							local d = selected()
							actions.close(prompt_bufnr)
							if not d then
								return
							end
							vim.ui.select({ "Yes, remove " .. d.name, "Cancel" }, { prompt = "Remove dependency?" }, function(choice)
								if choice and choice:match("^Yes") then
									local args = { "remove", d.name }
									if d.kind == "dev" then
										table.insert(args, "--dev")
									elseif d.kind == "build" then
										table.insert(args, "--build")
									end
									run_cargo(args, root, "cargo " .. table.concat(args, " "))
								end
							end)
						end)

						return true
					end,
				})
				:find()
		end)
	end)
end

return M
