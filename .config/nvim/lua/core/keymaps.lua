-- Leader keys must be set before plugins load
vim.g.mapleader = " "
vim.g.maplocalleader = ","

-- General editing
vim.keymap.set("i", "jk", "<Esc>", { desc = "[Edit] Exit insert mode" })
vim.keymap.set("v", "<", "<gv", { desc = "[Edit] Indent left and reselect" })
vim.keymap.set("v", ">", ">gv", { desc = "[Edit] Indent right and reselect" })
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "[Edit] Clear search highlight" })
vim.keymap.set("n", "<leader>w", "<cmd>update<CR>", { desc = "[Edit] Save buffer" })

-- Window navigation (mirrors terminal-mode <C-h/j/k/l>)
vim.keymap.set("n", "<C-h>", "<C-w>h", { desc = "[Win] Focus left window" })
vim.keymap.set("n", "<C-j>", "<C-w>j", { desc = "[Win] Focus lower window" })
vim.keymap.set("n", "<C-k>", "<C-w>k", { desc = "[Win] Focus upper window" })
vim.keymap.set("n", "<C-l>", "<C-w>l", { desc = "[Win] Focus right window" })

-- Buffer navigation
vim.keymap.set("n", "<S-h>", "<cmd>bprevious<CR>", { desc = "[Buf] Previous buffer" })
vim.keymap.set("n", "<S-l>", "<cmd>bnext<CR>", { desc = "[Buf] Next buffer" })
vim.keymap.set("n", "<leader>bd", "<cmd>bdelete<CR>", { desc = "[Buf] Delete buffer" })

-- Diagnostics
vim.keymap.set("n", "<leader>e", vim.diagnostic.open_float, { desc = "[Diag] Line diagnostics float" })
vim.keymap.set("n", "<leader>xq", vim.diagnostic.setqflist, { desc = "[Diag] Send diagnostics to quickfix" })
vim.keymap.set("n", "<leader>td", function()
	local enabled = vim.diagnostic.is_enabled()
	vim.diagnostic.enable(not enabled)
	vim.notify("Diagnostics " .. (enabled and "disabled" or "enabled"), vim.log.levels.INFO)
end, { desc = "[Toggle] Diagnostics on/off" })

-- Centered half-page scroll & search jumps
vim.keymap.set("n", "<C-d>", "<C-d>zz", { desc = "[Edit] Scroll down centered" })
vim.keymap.set("n", "<C-u>", "<C-u>zz", { desc = "[Edit] Scroll up centered" })
vim.keymap.set("n", "n", "nzzzv", { desc = "[Edit] Next search match centered" })
vim.keymap.set("n", "N", "Nzzzv", { desc = "[Edit] Prev search match centered" })

-- LSP keymaps scoped to LSP buffers (avoids eager `require("vim.lsp")` at startup)
-- Note: Neovim 0.12 already maps K (hover), grn (rename), gra (code action),
-- grr (references), gri (implementation), grt (type definition), gO (symbols).
vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("UserLspKeymaps", { clear = true }),
	callback = function(ev)
		local opts = function(desc)
			return { buffer = ev.buf, desc = desc }
		end

		vim.keymap.set("n", "gd", function()
			local tagname = vim.fn.expand("<cword>")
			local from = vim.fn.getpos(".")
			local win = vim.api.nvim_get_current_win()
			vim.lsp.buf.definition({
				on_list = function(list)
					if not vim.api.nvim_win_is_valid(win) then
						return
					end
					if #list.items == 1 then
						local item = list.items[1]
						local b = item.bufnr or vim.fn.bufadd(item.filename)
						vim.cmd("normal! m'")
						vim.fn.settagstack(win, { items = { { tagname = tagname, from = from } } }, "t")
						vim.bo[b].buflisted = true
						vim.api.nvim_win_set_buf(win, b)
						vim.api.nvim_win_set_cursor(win, { item.lnum, math.max(0, item.col - 1) })
						vim.cmd("normal! zvzz")
					else
						vim.fn.setqflist({}, " ", list)
						vim.cmd("botright copen")
					end
				end,
			})
		end, opts("[LSP] Go to definition"))
		vim.keymap.set("n", "gD", vim.lsp.buf.declaration, opts("[LSP] Go to declaration"))
		vim.keymap.set("n", "gr", vim.lsp.buf.references, opts("[LSP] Find references"))
		vim.keymap.set("n", "gi", vim.lsp.buf.implementation, opts("[LSP] Go to implementation"))
		vim.keymap.set("n", "gt", vim.lsp.buf.type_definition, opts("[LSP] Go to type definition"))
		vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts("[LSP] Rename symbol"))
		vim.keymap.set({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, opts("[LSP] Code action"))
		vim.keymap.set("n", "<leader>gf", function()
			local ok, conform = pcall(require, "conform")
			if ok then
				conform.format({ bufnr = ev.buf, async = true, lsp_format = "fallback" })
			else
				vim.lsp.buf.format({ bufnr = ev.buf, async = true })
			end
		end, opts("[LSP] Format buffer"))
		vim.keymap.set("n", "<leader>th", function()
			local cur = vim.lsp.inlay_hint.is_enabled({ bufnr = ev.buf })
			vim.lsp.inlay_hint.enable(not cur, { bufnr = ev.buf })
		end, opts("[Toggle] Inlay hints on/off"))
	end,
})
