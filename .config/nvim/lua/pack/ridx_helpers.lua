-- Lightweight Lua replacements for rustaceanvim's :RustLsp niceties,
-- built on ridx's supported LSP extensions (experimental/runnables,
-- ridx/expandMacro, ridx/modulePath, ridx/status) + native Neovim / rustc.
local M = {}

local function get_ridx_client(bufnr)
	local clients = vim.lsp.get_clients({ bufnr = bufnr, name = "ridx" })
	return clients[1]
end

local function notify(msg, level)
	vim.notify(msg, level or vim.log.levels.INFO, { title = "ridx" })
end

local function open_float(lines, opts)
	opts = opts or {}
	if #lines == 0 then
		return
	end
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].modifiable = false
	if opts.filetype then
		vim.bo[buf].filetype = opts.filetype
	end

	local max_width = math.max(40, math.floor(vim.o.columns * 0.8))
	local max_height = math.max(10, math.floor(vim.o.lines * 0.7))
	local width = 0
	for _, line in ipairs(lines) do
		width = math.max(width, #line)
	end
	width = math.min(max_width, math.max(40, width + 2))
	local height = math.min(max_height, #lines)

	local win = vim.api.nvim_open_win(buf, true, {
		relative = "cursor",
		row = 1,
		col = 0,
		width = width,
		height = height,
		style = "minimal",
		border = "rounded",
		title = opts.title and (" " .. opts.title .. " ") or nil,
		title_pos = opts.title and "center" or nil,
	})
	vim.wo[win].wrap = true
	vim.keymap.set("n", "q", function()
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
	end, { buffer = buf, silent = true, nowait = true })
	vim.keymap.set("n", "<Esc>", function()
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
	end, { buffer = buf, silent = true, nowait = true })
end

local function run_in_term(argv, cwd, title)
	vim.cmd("botright 15new")
	local buf = vim.api.nvim_get_current_buf()
	vim.bo[buf].bufhidden = "wipe"
	if title then
		pcall(vim.api.nvim_buf_set_name, buf, title)
	end
	vim.fn.jobstart(argv, {
		cwd = cwd,
		term = true,
	})
	vim.keymap.set("n", "q", "<cmd>bdelete!<CR>", { buffer = buf, silent = true, nowait = true })
end

local function workspace_root(bufnr)
	return vim.fs.root(bufnr, "Cargo.lock") or vim.fs.root(bufnr, "Cargo.toml") or vim.fn.getcwd()
end

local function runnable_argv(item)
	local args = item.args or {}
	local cargo = (args.overrideCargo and args.overrideCargo ~= vim.NIL) and args.overrideCargo or "cargo"
	local argv = { cargo }
	for _, a in ipairs(args.cargoArgs or {}) do
		table.insert(argv, a)
	end
	local exec_args = args.executableArgs or {}
	if #exec_args > 0 then
		table.insert(argv, "--")
		for _, a in ipairs(exec_args) do
			table.insert(argv, a)
		end
	end
	local cwd = (args.cwd and args.cwd ~= vim.NIL) and args.cwd or args.workspaceRoot
	return argv, cwd
end

local function is_test_runnable(item)
	local label = (item.label or ""):lower()
	local cargo_args = (item.args and item.args.cargoArgs) or {}
	return cargo_args[1] == "test" or label:find("test", 1, true) ~= nil
end

local function request_runnables(bufnr, at_cursor, cb)
	local client = get_ridx_client(bufnr)
	if not client then
		notify("ridx is not attached to this buffer", vim.log.levels.WARN)
		return
	end
	local params = {
		textDocument = vim.lsp.util.make_text_document_params(bufnr),
	}
	if at_cursor then
		local pos = vim.lsp.util.make_position_params(0, client.offset_encoding or "utf-16")
		params.position = pos.position
	end
	client:request("experimental/runnables", params, function(err, result)
		if err then
			notify("runnables failed: " .. (err.message or tostring(err)), vim.log.levels.ERROR)
			return
		end
		cb(result or {})
	end, bufnr)
end

function M.runnables(opts)
	opts = opts or {}
	local bufnr = vim.api.nvim_get_current_buf()
	request_runnables(bufnr, opts.at_cursor, function(items)
		if opts.filter then
			items = vim.tbl_filter(opts.filter, items)
		end
		if #items == 0 then
			notify(opts.empty_msg or "No runnables found", vim.log.levels.INFO)
			return
		end
		local function launch(item)
			local argv, cwd = runnable_argv(item)
			run_in_term(argv, cwd or workspace_root(bufnr), "ridx://" .. (item.label or "cargo"))
		end
		if opts.run_first or #items == 1 then
			launch(items[1])
			return
		end
		vim.ui.select(items, {
			prompt = opts.prompt or "Rust Runnables:",
			format_item = function(item)
				return item.label or "run"
			end,
		}, function(choice)
			if choice then
				launch(choice)
			end
		end)
	end)
end

function M.run_under_cursor()
	M.runnables({
		at_cursor = true,
		run_first = true,
		empty_msg = "No runnable under cursor",
	})
end

function M.testables()
	M.runnables({
		filter = is_test_runnable,
		prompt = "Rust Tests:",
		empty_msg = "No tests found in this file",
	})
end

function M.related_tests()
	M.runnables({
		at_cursor = true,
		filter = is_test_runnable,
		prompt = "Related Tests:",
		empty_msg = "No test runnable under cursor",
	})
end

function M.expand_macro()
	local bufnr = vim.api.nvim_get_current_buf()
	local client = get_ridx_client(bufnr)
	if not client then
		notify("ridx is not attached to this buffer", vim.log.levels.WARN)
		return
	end
	local params = vim.lsp.util.make_position_params(0, client.offset_encoding or "utf-16")
	client:request("ridx/expandMacro", params, function(err, result)
		if err then
			notify("expandMacro failed: " .. (err.message or tostring(err)), vim.log.levels.ERROR)
			return
		end
		if not result or result == vim.NIL or not result.expansion then
			notify("No expandable macro at cursor", vim.log.levels.INFO)
			return
		end
		local lines = vim.split(result.expansion, "\n", { plain = true })
		open_float(lines, {
			filetype = "rust",
			title = result.name and ("macro: " .. result.name) or "macro expansion",
		})
	end, bufnr)
end

function M.explain_error()
	local bufnr = vim.api.nvim_get_current_buf()
	local lnum = vim.api.nvim_win_get_cursor(0)[1] - 1
	local diags = vim.diagnostic.get(bufnr, { lnum = lnum })
	local code
	for _, d in ipairs(diags) do
		local c = tostring(d.code or "")
		code = c:match("(E%d%d%d%d)") or (d.message or ""):match("%[(E%d%d%d%d)%]")
		if code then
			break
		end
	end
	if not code then
		notify("No rustc error code (E####) on this line", vim.log.levels.INFO)
		return
	end
	local out = vim.system({ "rustc", "--explain", code }, { text = true }):wait()
	if out.code ~= 0 then
		notify("rustc --explain " .. code .. " failed: " .. (out.stderr or ""), vim.log.levels.ERROR)
		return
	end
	local lines = vim.split(out.stdout or "", "\n", { plain = true })
	open_float(lines, { filetype = "markdown", title = "rustc --explain " .. code })
end

function M.open_cargo()
	local bufnr = vim.api.nvim_get_current_buf()
	local cargo = vim.fs.root(bufnr, "Cargo.toml")
	if not cargo then
		notify("No Cargo.toml found", vim.log.levels.WARN)
		return
	end
	vim.cmd.edit(vim.fs.joinpath(cargo, "Cargo.toml"))
end

function M.parent_module()
	local file = vim.api.nvim_buf_get_name(0)
	local dir = vim.fs.dirname(file)
	local base = vim.fs.basename(file)
	local candidates = {}

	if base == "mod.rs" then
		local parent = vim.fs.dirname(dir)
		local modname = vim.fs.basename(dir)
		table.insert(candidates, vim.fs.joinpath(parent, "mod.rs"))
		table.insert(candidates, vim.fs.joinpath(parent, "lib.rs"))
		table.insert(candidates, vim.fs.joinpath(parent, "main.rs"))
		table.insert(candidates, vim.fs.joinpath(vim.fs.dirname(parent), modname .. ".rs"))
	elseif base == "lib.rs" or base == "main.rs" then
		notify("Already at crate root (" .. base .. ")", vim.log.levels.INFO)
		return
	else
		table.insert(candidates, vim.fs.joinpath(dir, "mod.rs"))
		table.insert(candidates, vim.fs.joinpath(dir, "lib.rs"))
		table.insert(candidates, vim.fs.joinpath(dir, "main.rs"))
		local parent = vim.fs.dirname(dir)
		local dirname = vim.fs.basename(dir)
		table.insert(candidates, vim.fs.joinpath(parent, dirname .. ".rs"))
	end

	for _, path in ipairs(candidates) do
		if path ~= file and vim.uv.fs_stat(path) then
			vim.cmd.edit(path)
			return
		end
	end

	local bufnr = vim.api.nvim_get_current_buf()
	local client = get_ridx_client(bufnr)
	if client then
		client:request("ridx/modulePath", {
			textDocument = vim.lsp.util.make_text_document_params(bufnr),
		}, function(err, res)
			if not err and type(res) == "string" then
				notify("Module path: " .. res)
			else
				notify("Could not locate parent module file", vim.log.levels.WARN)
			end
		end, bufnr)
	else
		notify("Could not locate parent module file", vim.log.levels.WARN)
	end
end

function M.reindex(all_features)
	local bufnr = vim.api.nvim_get_current_buf()
	local root = workspace_root(bufnr)
	local argv = { "ridx", "index", "." }
	if all_features then
		table.insert(argv, "--all-features")
	end
	run_in_term(argv, root, "ridx://index")
end

function M.status()
	local bufnr = vim.api.nvim_get_current_buf()
	local client = get_ridx_client(bufnr)
	if not client then
		notify("ridx is not attached to this buffer", vim.log.levels.WARN)
		return
	end
	client:request("ridx/status", {
		textDocument = vim.lsp.util.make_text_document_params(bufnr),
	}, function(err, result)
		if err then
			notify("status failed: " .. (err.message or tostring(err)), vim.log.levels.ERROR)
			return
		end
		local lines = vim.split(vim.inspect(result), "\n", { plain = true })
		open_float(lines, { filetype = "lua", title = "ridx status" })
	end, bufnr)
end

return M
