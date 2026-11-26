local M = {}

M.languages = {
	"python",
	"lua",
	"rust",
	"go",
	"c",
	"cpp",
	"ocaml",
}

M.setup = function()
	require("nvim-treesitter").install(M.languages)

	vim.api.nvim_create_autocmd("FileType", {
		pattern = M.languages,
		callback = function()
			vim.treesitter.start()
		end,
	})
end

return M
