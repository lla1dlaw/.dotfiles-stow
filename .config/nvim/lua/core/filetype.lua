vim.filetype.add({
	extension = {
		ipynb = "ipynb",
	},
	pattern = {
		["%.zshrc"] = "zsh",
		["%.zprofile"] = "zsh",
		["%.zlogin"] = "zsh",
		["%.zshenv"] = "zsh",
		["%.zsh"] = "zsh",
	},
})
