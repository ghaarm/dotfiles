return {
  "nvim-telescope/telescope.nvim",
  version = "*",
  dependencies = {
    "nvim-lua/plenary.nvim",
    { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
    "nvim-tree/nvim-web-devicons",
  },
  config = function()
    local telescope = require("telescope")
    local actions = require("telescope.actions")
    telescope.setup({
      defaults = {
        layout_strategy = "flex",
        layout_config = {
          width = 0.95,
          height = 0.90,
          flex = { flip_columns = 100 },
          horizontal = { preview_width = 0.5, preview_cutoff = 100 },
          vertical = { preview_height = 0.45, preview_cutoff = 1 },
        },
        path_display = { "smart" },
        mappings = { i = {
          ["<C-k>"] = actions.move_selection_previous,
          ["<C-j>"] = actions.move_selection_next,
        } },
      },
    })
    telescope.load_extension("fzf")
    local keymap = vim.keymap
    keymap.set("n", "<leader>ff", "<cmd>Telescope find_files<cr>", { desc = "Fuzzy find files" })
    keymap.set("n", "<leader>fr", "<cmd>Telescope oldfiles<cr>", { desc = "Fuzzy find recent files" })
    keymap.set("n", "<leader>fs", "<cmd>Telescope live_grep<cr>", { desc = "Find string in cwd" })
    keymap.set("n", "<leader>fc", "<cmd>Telescope grep_string<cr>", { desc = "Find string under cursor" })
    keymap.set("n", "<leader>fb", "<cmd>Telescope buffers<cr>", { desc = "Fuzzy find open buffers" })
    local function set_prompt_color()
      for _, group in ipairs({ "TelescopePromptNormal", "TelescopePromptPrefix", "TelescopePromptBorder" }) do
        vim.api.nvim_set_hl(0, group, { fg = "#d78700" })
      end
      vim.api.nvim_set_hl(0, "TelescopePromptTitle", { fg = "#d78700", bold = true })
    end
    vim.api.nvim_create_autocmd("ColorScheme", { callback = set_prompt_color })
    set_prompt_color()
  end,
}
