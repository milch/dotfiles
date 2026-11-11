local bind = vim.keymap.set

bind("n", "<leader>xl", function()
	require("lazy").home()
end, { desc = "Show lazy plugin manager", silent = true, noremap = true })

local rainbow_highlight = {
	RainbowRed = "#E06C75",
	RainbowYellow = "#E5C07B",
	RainbowBlue = "#61AFEF",
	RainbowOrange = "#D19A66",
	RainbowGreen = "#98C379",
	RainbowViolet = "#C678DD",
	RainbowCyan = "#56B6C2",
}

for group, color in pairs(rainbow_highlight) do
	vim.api.nvim_set_hl(0, group, { fg = color })
end

return {
	{ "nvim-lua/plenary.nvim", lazy = true }, -- Everything uses plenary
	-- Editor
	{
		"kylechui/nvim-surround",
		event = "VeryLazy",
		opts = {
			aliases = {
				["b"] = { ")", "]", "}" },
				["q"] = { '"', "'", "`" },
				["s"] = { "}", "]", ")", ">", '"', "'", "`" },
			},
		},
	},

	{
		"nvim-mini/mini.icons",
		lazy = true,
		config = function()
			require("mini.icons").setup()
			MiniIcons.mock_nvim_web_devicons()
		end,
	},

	-- Utils
	{
		"pocco81/auto-save.nvim",
		event = { "LazyFile" },
		config = function()
			require("auto-save").setup({
				-- Only trigger when changing files. The default is annoying with linters
				-- that trigger on file save, as it makes it impossible to make some
				-- types of changes (e.g. add empty lines)
				trigger_events = { "FocusLost", "BufLeave" },
			})
			-- Something is causing the trigger events above to be ignored
			-- until AS is toggled off and on again
			require("auto-save").off()
			require("auto-save").on()
		end,
	},

	{
		-- Automatically set the indent width based on what is already used in the file
		"nmac427/guess-indent.nvim",
		lazy = false,
		opts = {},
	},

	{
		"folke/which-key.nvim",
		event = "VeryLazy",
		init = function()
			vim.o.timeout = true
			vim.o.timeoutlen = 300
		end,
		opts = {},
	},

	{
		"kevinhwang91/nvim-bqf",
		ft = "qf",
		opts = {
			auto_resize_height = true,
		},
	},
	{
		"folke/trouble.nvim",
		dependencies = {
			"nvim-mini/mini.icons",
		},
		opts = {
			auto_open = false, -- automatically open the list when you have diagnostics
			auto_close = true, -- automatically close the list when you have no diagnostics
		},
		cmd = "Trouble",
		-- stylua: ignore
		keys = {
			{ "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>",                                         desc = "Diagnostics (Trouble)" },
			{ "<leader>xs", "<cmd>Trouble lsp_document_symbols toggle focus=false win.position=right<cr>", desc = "LSP Document Symbols (Trouble)" },
		},
	},
	{
		"folke/snacks.nvim",
		priority = 1000,
		lazy = false,
		init = function()
			vim.api.nvim_create_autocmd("User", {
				pattern = "VeryLazy",
				-- stylua: ignore
				callback = function()
					vim.g.snacks_animate = false

					Snacks.toggle.option("spell", { name = "Spelling" }):map("<leader>as")
					Snacks.toggle.option("wrap", { name = "Wrap" }):map("<leader>aw")
					Snacks.toggle.option("relativenumber", { name = "Relative Number" }):map("<leader>aL")
					Snacks.toggle.new({
						name = "Buffer Format on Save",
						get = function()
							return not vim.b.disable_autoformat
						end,
						set = function(enabled)
							vim.b.disable_autoformat = not enabled
						end,
					}):map("<leader>af")
					Snacks.toggle.new({
						name = "Global Format on Save",
						get = function()
							return not vim.g.disable_autoformat
						end,
						set = function(enabled)
							vim.g.disable_autoformat = not enabled
						end,
					}):map("<leader>aF")
					Snacks.toggle.new({
						name = "Harper",
						get = function()
							return vim.lsp.is_enabled("harper_ls")
						end,
						set = function(enabled)
							vim.lsp.enable("harper_ls", enabled)
						end,
					}):map("<leader>aH")
					Snacks.toggle.diagnostics():map("<leader>ad")
					Snacks.toggle.line_number():map("<leader>al")
					Snacks.toggle.treesitter():map("<leader>aT")
					Snacks.toggle.inlay_hints():map("<leader>ah")
					Snacks.toggle.dim():map("<leader>aD")
				end,
			})
		end,
		---@module 'snacks'
		---@type snacks.Config
		opts = {
			bigfile = { enabled = true },
			image = {
				doc = {
					enabled = true,
					inline = true,
				},
				math = {
					enabled = true,
				},
			},
			picker = {
				enabled = true,
				win = {
					input = {
						keys = {
							["<C-j>"] = { "list_down", mode = { "i", "n" } },
							["<C-k>"] = { "list_up", mode = { "i", "n" } },
						},
					},
				},
				sources = {
					grep = { layout = { preset = "dropdown" } },
					grep_buffers = { layout = { preset = "dropdown" } },
					grep_word = { layout = { preset = "dropdown" } },
					lsp_workspace_symbols = { layout = { preset = "dropdown" } },
					todo = { layout = { preset = "dropdown" } },
				},
			},
			notifier = {},
			quickfile = {},
			statuscolumn = { enabled = true },
			indent = {
				enabled = true,
				indent = {
					priority = 1,
					char = "│",
					only_scope = false, -- only show indent guides of the scope
					only_current = false, -- only show indent guides in the current window
					hl = vim.tbl_keys(rainbow_highlight),
				},
				scope = {
					char = "┆",
					only_current = true,
					hl = "IblScope", -- For whatever reason the default in catppuccin is different between IBL & Snacks scope, and the IBL scope has better contrast
				},
			},
		},
		-- stylua: ignore
		keys = {
			{ "<leader>xn",  function() Snacks.notifier.show_history() end, desc = "Show notification history" },
			{ "<leader>xz",  function() Snacks.zen() end, desc = "Toggle Zen Mode" },
			{ "<leader>xZ",  function() Snacks.zen.zoom() end, desc = "Toggle Zoom" },
			{ "<leader>cR", function() Snacks.rename.rename_file() end, desc = "Rename File" },
		},
	},
	{
		"folke/flash.nvim",
		event = "VeryLazy",
		---@module 'flash'
		---@type Flash.Config
		opts = {
			search = {
				mode = "fuzzy",
			},
			jump = {
				-- Automatically jump if there is only one match
				autojump = true,
			},
			modes = {
				-- Disable flash for fFtT movements
				char = {
					enabled = false,
				},
			},
		},
		-- stylua: ignore
		keys = {
			{ "s",     mode = { "n", "x", "o" }, function() require("flash").jump() end,              desc = "Flash" },
			{ "S",     mode = { "n", "x", "o" }, function() require("flash").treesitter() end,        desc = "Flash Treesitter" },
			{ "r",     mode = "o",               function() require("flash").remote() end,            desc = "Remote Flash" },
			{ "R",     mode = { "o", "x" },      function() require("flash").treesitter_search() end, desc = "Treesitter Search" },
			{ "<c-s>", mode = { "c" },           function() require("flash").toggle() end,            desc = "Toggle Flash Search" },
		},
	},
}
