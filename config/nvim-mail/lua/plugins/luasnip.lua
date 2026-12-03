return {
  "L3MON4D3/LuaSnip",
  event = { "BufReadPre", "BufNewFile" },
  config = function()
    require("luasnip.loaders.from_snipmate").load({ paths = vim.fn.stdpath("config") .. "/snippets/" })
    -- Lade LuaSnip-Snippets aus einem separaten Ordner
    require("luasnip.loaders.from_lua").load({ paths = vim.fn.stdpath("config") .. "/snippets/" })
    vim.keymap.set("n", "<Leader>es", function()
      local scan = require("plenary.scandir")

      -- Expand the home directory
      local snippet_dir = vim.fn.stdpath("config") .. "/snippets"

      -- Scan the snippets directory for files
      local snippet_files = scan.scan_dir(snippet_dir, { depth = 1, add_dirs = false })

      -- Get just the filenames
      local choices = {}
      for _, file in ipairs(snippet_files) do
        table.insert(choices, vim.fn.fnamemodify(file, ":t"))
      end

      -- Display choices in a selection window
      vim.ui.select(choices, { prompt = "Select a snippet file to edit:" }, function(choice)
        if choice then
          -- Find the full path of the selected file
          local full_path = snippet_dir .. "/" .. choice
          vim.cmd("edit " .. full_path)
        else
          print("Keine Datei ausgewählt.")
        end
      end)
    end, { desc = "Edit snippet" })

    -- Keymaps für LuaSnip
    local ls = require("luasnip")
    -- from TJ DeVries https://www.youtube.com/watch?v=Dn800rlPIho&t=964s Min 9:17
    -- c-k is expansion key
    -- expand the current item or jump to the next item in the snippet
    ls.config.setup({
      enable_autosnippets = true,
      -- optional, macht Autosnippets reaktiver:
      -- updateevents = "TextChanged,TextChangedI",
    })
    vim.keymap.set({ "i" }, "<C-K>", function()
      if ls.expand_or_jumpable() then
        ls.expand_or_jump()
      end
    end, { silent = true })

    -- c-j is jump backwards key
    -- this always moves to the previous idem in the snippet
    vim.keymap.set({ "i", "s" }, "<C-J>", function()
      if ls.jumpable(-1) then
        ls.jump(-1)
      end
    end, { silent = true })

    -- c-l is selecting within a list of options
    -- this is useful for choiec nodes (introduced in episode 2)
    vim.keymap.set({ "i", "s" }, "<C-L>", function()
      if ls.choice_active() then
        ls.change_choice(1)
      end
    end)
    vim.keymap.set({ "i", "s" }, "<C-H>", function()
      if ls.choice_active() then
        ls.change_choice(-1)
      end
    end)
    -- shortcut to source luasnip file again, which will reload snippets
    vim.keymap.set(
      "n",
      "<leader><leader>s",
      "<cmd>source " .. vim.fn.stdpath("config") .. "/lua/plugins/luasnip.lua<CR>",
      { noremap = true, silent = true }
    )
  end,
}
