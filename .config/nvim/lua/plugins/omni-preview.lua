return {
	"sylvanfranklin/omni-preview.nvim",
	dependencies = {
		-- Typst
		{ "lla1dlaw/typst_previewer", lazy = true },
		-- CSV
		{ "hat0uma/csvview.nvim", lazy = true },
        { "toppair/peek.nvim", lazy = true, build = "deno task --quiet build:fast" },
	},
	opts = {},
	keys = {
		{ "<leader>po", "<cmd>OmniPreview start<CR>", desc = "OmniPreview Start" },
		{ "<leader>pc", "<cmd>OmniPreview stop<CR>", desc = "OmniPreview Stop" },
	},
}
