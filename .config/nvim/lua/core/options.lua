-- Tab behavior
vim.o.expandtab = true
vim.o.tabstop = 4
vim.o.softtabstop = 4
vim.o.shiftwidth = 4

-- Line display
vim.o.relativenumber = true
vim.o.number = true
vim.o.cursorline = true
vim.o.wrap = false
vim.o.colorcolumn = "80"

-- Responsiveness and visual stability
vim.o.updatetime = 200
vim.o.signcolumn = "yes"

-- Native fuzzy command-line tab-complete popup menu (fallback & Ex commands)
vim.o.wildmode = "longest:full,full"
vim.o.wildoptions = "pum,fuzzy"
vim.o.wildignorecase = true
