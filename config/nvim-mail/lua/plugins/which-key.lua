return {
  "folke/which-key.nvim",
  event = "VeryLazy",
  init = function()
    vim.o.timeout = true
    vim.o.timeoutlen = 500
  end,
  opts = {
    preset = "classic",
    plugins = {
      marks = true,
      registers = true,
      spelling = { enabled = true, suggestions = 10 },
      presets = {
        operators = false, motions = false, text_objects = false,
        windows = false, nav = false, z = false, g = false,
      },
    },
  },
  config = function(_, opts)
    local wk = require("which-key")
    wk.setup(opts)
    wk.add({
      { "<leader>m", group = "Mail" },
      { "<leader><leader>", group = "quick" },
      { "<leader><leader>x", desc = "Source current file" },
    })
  end,
}
