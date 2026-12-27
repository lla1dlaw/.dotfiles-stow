local M = {}

local MODES = { "n", "i", "v", "x", "o", "t", "c" }

local NOISE_PATTERNS = {
	"^<Plug>",
	"^<SNR>",
	"^<Lua ",
	"^<LeftMouse>",
	"^<RightMouse>",
	"^<MiddleMouse>",
	"^<2%-",
	"^<3%-",
	"^<4%-",
	"^<ScrollWheel",
	"^<MouseMove>",
	"^<S%-ScrollWheel",
	"^<C%-ScrollWheel",
	"^<M%-ScrollWheel",
	"^<LeftDrag>",
	"^<LeftRelease>",
	"^<RightDrag>",
	"^<RightRelease>",
	"^<MiddleDrag>",
	"^<MiddleRelease>",
}

local function is_noise_lhs(lhs)
	for _, pat in ipairs(NOISE_PATTERNS) do
		if lhs:match(pat) then
			return true
		end
	end
	return false
end

local function is_active_map(m)
	-- Skip explicit no-ops and empty mappings
	if m.rhs then
		local r = m.rhs:lower()
		if r == "<nop>" or r == "" then
			return false
		end
	elseif not m.callback then
		return false
	end
	if not m.lhs or m.lhs == "" or is_noise_lhs(m.lhs) then
		return false
	end
	return true
end

local function pretty_lhs(lhs)
	local leader = vim.g.mapleader
	local localleader = vim.g.maplocalleader
	if leader and leader ~= "" then
		if lhs == leader .. leader then
			return "<leader><leader>"
		elseif lhs:sub(1, #leader) == leader then
			lhs = "<leader>" .. lhs:sub(#leader + 1)
		end
	end
	if localleader and localleader ~= "" and localleader ~= leader then
		if lhs:sub(1, #localleader) == localleader then
			lhs = "<localleader>" .. lhs:sub(#localleader + 1)
		end
	end
	return lhs
end

local function map_target(m)
	if m.rhs and m.rhs ~= "" then
		return m.rhs
	end
	if m.callback then
		local info = debug.getinfo(m.callback, "S")
		if info and info.short_src then
			return info.short_src .. ":" .. (info.linedefined or "?")
		end
		return "<Lua function>"
	end
	return ""
end

local function collect_keymaps(bufnr, opts)
	opts = opts or {}
	local only_buf = opts.only_buf or false
	local include_undescribed = opts.include_undescribed or false

	-- Key by mode + raw lhs so buffer-local maps override shadowed globals
	local active = {}
	local order = {}

	local function add(m, scope)
		if not is_active_map(m) then
			return
		end
		local desc = m.desc and vim.trim(m.desc) or ""
		if desc == "" and not include_undescribed then
			return
		end
		local key = m.mode .. "\0" .. m.lhs
		if not active[key] then
			table.insert(order, key)
		end
		active[key] = {
			kind = "keymap",
			mode = m.mode,
			scope = scope,
			lhs = m.lhs,
			pretty = pretty_lhs(m.lhs),
			desc = desc ~= "" and desc or map_target(m),
			has_desc = desc ~= "",
			target = map_target(m),
			map = m,
			bufnr = bufnr,
		}
	end

	if not only_buf then
		for _, mode in ipairs(MODES) do
			for _, m in ipairs(vim.api.nvim_get_keymap(mode)) do
				add(m, "global")
			end
		end
	end

	if vim.api.nvim_buf_is_valid(bufnr) then
		for _, mode in ipairs(MODES) do
			for _, m in ipairs(vim.api.nvim_buf_get_keymap(bufnr, mode)) do
				add(m, "buf")
			end
		end
	end

	local items = {}
	for _, key in ipairs(order) do
		table.insert(items, active[key])
	end

	table.sort(items, function(a, b)
		if a.has_desc ~= b.has_desc then
			return a.has_desc
		end
		if a.scope ~= b.scope then
			return a.scope == "buf"
		end
		if a.desc ~= b.desc then
			return a.desc < b.desc
		end
		return a.pretty < b.pretty
	end)

	return items
end

local function collect_commands(bufnr)
	local seen = {}
	local items = {}

	local function add_cmds(tbl, scope)
		for name, cmd in pairs(tbl) do
			if not seen[name] then
				seen[name] = true
				local desc = (cmd.definition and cmd.definition ~= "") and cmd.definition or ""
				table.insert(items, {
					kind = "command",
					mode = ":",
					scope = scope,
					name = name,
					pretty = ":" .. name,
					desc = desc ~= "" and desc or ("Run :" .. name),
					nargs = cmd.nargs or "0",
					bufnr = bufnr,
				})
			end
		end
	end

	if vim.api.nvim_buf_is_valid(bufnr) then
		add_cmds(vim.api.nvim_buf_get_commands(bufnr, {}), "buf")
	end
	add_cmds(vim.api.nvim_get_commands({}), "global")

	table.sort(items, function(a, b)
		if a.scope ~= b.scope then
			return a.scope == "buf"
		end
		return a.name < b.name
	end)

	return items
end

local function execute_entry(entry)
	if not entry then
		return
	end
	if entry.kind == "command" then
		if entry.nargs == "0" then
			vim.cmd(entry.name)
		else
			vim.api.nvim_feedkeys(":" .. entry.name .. " ", "n", false)
		end
		return
	end

	local m = entry.map
	-- Ensure the callback runs in the originating buffer context
	if m.callback then
		local ok, err = pcall(m.callback)
		if not ok then
			vim.notify("Keymap failed (" .. entry.pretty .. "): " .. tostring(err), vim.log.levels.ERROR)
		end
		return
	end

	if m.rhs and m.rhs ~= "" then
		local mode = entry.mode
		if mode == "i" then
			vim.cmd("startinsert")
		elseif mode == "t" then
			vim.cmd("startinsert")
		elseif mode == "c" then
			vim.api.nvim_feedkeys(m.rhs, "n", false)
			return
		end
		local keys = vim.api.nvim_replace_termcodes(m.rhs, true, false, true)
		vim.api.nvim_feedkeys(keys, m.noremap == 1 and "n" or "m", false)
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

local function open_picker(opts)
	opts = opts or {}
	local source = opts.source or "keymaps" -- "keymaps" | "commands" | "both"
	local only_buf = opts.only_buf or false
	local include_undescribed = opts.include_undescribed or false
	local bufnr = vim.api.nvim_get_current_buf()

	local entries = {}
	if source == "keymaps" or source == "both" then
		vim.list_extend(entries, collect_keymaps(bufnr, {
			only_buf = only_buf,
			include_undescribed = include_undescribed,
		}))
	end
	if source == "commands" or source == "both" then
		vim.list_extend(entries, collect_commands(bufnr))
	end

	ensure_telescope()
	local pickers = require("telescope.pickers")
	local finders = require("telescope.finders")
	local conf = require("telescope.config").values
	local actions = require("telescope.actions")
	local action_state = require("telescope.actions.state")
	local previewers = require("telescope.previewers")

	local title_map = {
		keymaps = "Active Keymaps",
		commands = "Active Commands",
		both = "Command & Keymap Palette",
	}
	local scope_tag = only_buf and "buf-only" or "global+buf"
	local extra_tag = include_undescribed and " +unnamed" or ""
	local title = string.format(
		"%s (%s%s)  [<CR> run | <C-g> buf/all | <C-a> unnamed]",
		title_map[source],
		scope_tag,
		extra_tag
	)

	pickers
		.new({}, {
			prompt_title = title,
			finder = finders.new_table({
				results = entries,
				entry_maker = function(e)
					local badge = e.scope == "buf" and "buf" or "glb"
					local display = string.format("[%s] [%s]  %-20s  %s", e.mode, badge, e.pretty, e.desc)
					return {
						value = e,
						display = display,
						ordinal = e.pretty .. " " .. e.desc .. " " .. e.mode .. " " .. e.scope .. " " .. e.kind,
					}
				end,
			}),
			sorter = conf.generic_sorter({}),
			previewer = previewers.new_buffer_previewer({
				title = "Details",
				define_preview = function(self, entry)
					local e = entry.value
					local lines
					if e.kind == "command" then
						lines = {
							"# " .. e.pretty,
							"",
							"- **Type:** User command",
							"- **Scope:** " .. e.scope,
							"- **Args:** " .. e.nargs,
							"- **Description:** " .. e.desc,
						}
					else
						local m = e.map
						lines = {
							"# `" .. e.pretty .. "`",
							"",
							e.desc,
							"",
							"- **Mode:** `" .. e.mode .. "`",
							"- **Scope:** " .. e.scope,
							"- **Raw LHS:** `" .. e.lhs .. "`",
							"- **Target:** `" .. e.target .. "`",
							"- **Silent:** " .. tostring(m.silent == 1) .. " | **Noremap:** " .. tostring(m.noremap == 1),
						}
					end
					vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
					vim.bo[self.state.bufnr].filetype = "markdown"
					vim.wo[self.state.winid].wrap = true
				end,
			}),
			attach_mappings = function(prompt_bufnr, map)
				actions.select_default:replace(function()
					local sel = action_state.get_selected_entry()
					actions.close(prompt_bufnr)
					if sel then
						vim.schedule(function()
							execute_entry(sel.value)
						end)
					end
				end)

				map({ "i", "n" }, "<C-g>", function()
					actions.close(prompt_bufnr)
					open_picker({
						source = source,
						only_buf = not only_buf,
						include_undescribed = include_undescribed,
					})
				end)

				map({ "i", "n" }, "<C-a>", function()
					actions.close(prompt_bufnr)
					open_picker({
						source = source,
						only_buf = only_buf,
						include_undescribed = not include_undescribed,
					})
				end)

				return true
			end,
		})
		:find()
end

function M.keymaps()
	open_picker({ source = "keymaps" })
end

function M.commands()
	open_picker({ source = "commands" })
end

function M.palette()
	open_picker({ source = "both" })
end

return M
