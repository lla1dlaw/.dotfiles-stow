-- Override settings/hooks only; Neovim 0.11+ merges this on top of nvim-lspconfig defaults.
local function set_python_path(command)
	local path = command.args
	local clients = vim.lsp.get_clients({
		bufnr = vim.api.nvim_get_current_buf(),
		name = "basedpyright",
	})
	for _, client in ipairs(clients) do
		if client.settings then
			client.settings.python =
				vim.tbl_deep_extend("force", client.settings.python or {}, { pythonPath = path })
		else
			client.config.settings =
				vim.tbl_deep_extend("force", client.config.settings or {}, { python = { pythonPath = path } })
		end
		client:notify("workspace/didChangeConfiguration", { settings = nil })
	end
end

---@type vim.lsp.Config
return {
	settings = {
		basedpyright = {
			analysis = {
				autoSearchPaths = true,
				useLibraryCodeForTypes = true,
				diagnosticMode = "openFilesOnly",
				typeCheckingMode = "basic",
				diagnosticSeverityOverrides = {
					reportAny = false,
					reportMissingTypeStubs = false,
					reportUnusedImport = false,
					reportUnusedCallResult = false,
					reportUnknownVariableType = false,
					reportUnknownMemberType = false,
					reportUnknownArgumentType = false,
					reportOptionalMemberAccess = false,
				},
			},
		},
	},
	on_init = function(client)
		local root_dir = client.root_dir or (client.workspace_folders and client.workspace_folders[1].name)
		if not root_dir then
			return
		end

		-- Prioritize .venv (uv default) over venv
		for _, path in ipairs({
			root_dir .. "/.venv/bin/python",
			root_dir .. "/venv/bin/python",
		}) do
			if vim.fn.executable(path) == 1 then
				if client.settings then
					client.settings.python =
						vim.tbl_deep_extend("force", client.settings.python or {}, { pythonPath = path })
				else
					client.config.settings =
						vim.tbl_deep_extend("force", client.config.settings or {}, { python = { pythonPath = path } })
				end
				client:notify("workspace/didChangeConfiguration", { settings = nil })
				break
			end
		end
	end,
	on_attach = function(client, bufnr)
		vim.api.nvim_buf_create_user_command(bufnr, "LspBasedPyrightOrganizeImports", function()
			---@diagnostic disable-next-line: param-type-mismatch
			client:request("workspace/executeCommand", {
				command = "basedpyright.organizeimports",
				arguments = { vim.uri_from_bufnr(bufnr) },
			}, nil, bufnr)
		end, { desc = "Organize Imports" })

		vim.api.nvim_buf_create_user_command(bufnr, "LspBasedPyrightSetPythonPath", set_python_path, {
			desc = "Reconfigure basedpyright with the provided python path",
			nargs = 1,
			complete = "file",
		})
	end,
}
