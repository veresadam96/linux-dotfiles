-- Installing parsers requires `tree-sitter-cli`
local parsers = {
	"angular",
	"bash",
	"css",
	"gdscript",
	"html",
	"java",
	"javascript",
	"json",
	"python",
	"scss",
	"tsx",
	"typescript",
	"vue",
}

return {
	{ -- Parsers and queries for highlighting and folding
		"nvim-treesitter/nvim-treesitter",
		lazy = false,
		build = ":TSUpdate",
		config = function()
			-- No-op for parsers that are already installed
			if vim.fn.executable("tree-sitter") == 1 then
				require("nvim-treesitter").install(parsers)
			end

			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup("treesitter-start", { clear = true }),
				callback = function(args)
					-- Fails when there is no parser for the filetype, which is fine
					pcall(vim.treesitter.start, args.buf)
				end,
			})
		end,
	},
}
