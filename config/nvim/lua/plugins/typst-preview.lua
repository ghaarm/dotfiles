-- https://github.com/chomosuke/typst-preview.nvim
--
return {
  "chomosuke/typst-preview.nvim",
  version = "1.*",
  ft = "typst",
  cmd = {
    "TypstPreview",
    "TypstPreviewStop",
    "TypstPreviewToggle",
    "TypstPreviewUpdate",
    "TypstPreviewSyncCursor",
    "TypstPreviewFollowCursor",
    "TypstPreviewNoFollowCursor",
    "TypstPreviewFollowCursorToggle",
  },

  opts = {
    debug = false, -- Log: stdpath('data')/typst-preview/log.txt
    -- open_cmd = [[open -na "Google Chrome" --args --app="%s"]],
    open_cmd = require("core.platform").typst_preview_open_cmd,
    port = 0, -- freien Port automatisch wählen
    host = "127.0.0.1", -- Vorschau nur lokal bereitstellen
    invert_colors = "never", -- mögliche Werte: never, always, auto
    partial_rendering = false, -- bei großen Dokumenten nur den sichtbaren Bereich rendern
    follow_cursor = false, -- kein automatisches Scrollen bei Cursorbewegungen

    -- Der Wrapper startet Tinymist in /, damit --root / korrekt aufgelöst wird.
    dependencies_bin = {
      tinymist = vim.fn.stdpath("config") .. "/bin/tinymist-preview",
    },

    -- Zusätzliche Previewer-Argumente, z. B. { "--input=ver=draft" }.
    extra_args = nil,

    -- Absoluten Imports denselben Root wie beim PDF-Kompilieren geben.
    get_root = function()
      local root = os.getenv("TYPST_ROOT")
      if root and root ~= "" then
        return root
      end
      return "/"
    end,

    -- Für Projekte mit einer separaten Hauptdatei kann diese Funktion angepasst werden.
    get_main_file = function(path_of_buffer)
      return path_of_buffer
    end,
  },

  config = function(_, opts)
    local handout = false
    local transparent = false

    -- Tinymist liest diese Werte bei jedem Start der Vorschau neu ein.
    opts.extra_args = function()
      return {
        "--input=handout=" .. tostring(handout),
        "--input=transparent=" .. tostring(transparent),
      }
    end
    require("typst-preview").setup(opts)

    -- Auch eine mit :TypstPreview gestartete Vorschau erkennen.
    local function preview_is_running()
      local path = vim.api.nvim_buf_get_name(0)
      if path == "" then
        return false
      end
      local main_file = require("typst-preview.config").opts.get_main_file(path)
      return require("typst-preview.servers").get(main_file) ~= nil
    end
    --
    -- Schließt nur Chrome-Fenster mit einer lokalen Typst-Preview.
    -- Chrome selbst wird nicht beendet.
    -- local function close_typst_chrome_window()
    --   local script = [[
    --     tell application "Google Chrome"
    --       repeat with w in windows
    --         try
    --           if URL of active tab of w starts with "http://127.0.0.1:" then
    --             close w
    --           end if
    --         end try
    --       end repeat
    --     end tell
    --   ]]
    --
    --   vim.system({ "osascript", "-e", script })
    -- end
    --
    -- -- Startet bzw. stoppt die Typst-Vorschau.
    -- -- Beim Stoppen wird zusätzlich das zugehörige Chrome-Fenster geschlossen.
    -- local function toggle_typst_preview()
    --   if preview_is_running() then
    --     vim.cmd("TypstPreviewStop")
    --     close_typst_chrome_window()
    --   else
    --     vim.cmd("TypstPreview")
    --   end
    -- end
    --
    -- -- Vorschau explizit stoppen und zugehöriges Chrome-Fenster schließen.
    -- local function stop_typst_preview()
    --   vim.cmd("TypstPreviewStop")
    --   close_typst_chrome_window()
    -- end
    --
    -- local function update_typst_inputs()
    --   local was_running = preview_is_running()
    --
    --   -- Alte Vorschau zuerst beenden
    --   if was_running then
    --     vim.cmd("TypstPreviewStop")
    --     close_typst_chrome_window()
    --   end
    --
    --   -- Vorschau mit den aktuellen Parametern starten.
    --   if was_running then
    --     vim.cmd("TypstPreview")
    --   end
    -- end

    -- Vorschau starten oder stoppen
    local function toggle_typst_preview()
      if preview_is_running() then
        vim.cmd("TypstPreviewStop")
      else
        vim.cmd("TypstPreview")
      end
    end

    -- Vorschau stoppen
    local function stop_typst_preview()
      vim.cmd("TypstPreviewStop")
    end

    -- Vorschau bei geänderten Touying-Parametern neu starten
    local function update_typst_inputs()
      local was_running = preview_is_running()

      if was_running then
        vim.cmd("TypstPreviewStop")
        vim.cmd("TypstPreview")
      end
    end
    local function toggle_typst_handout()
      handout = not handout
      if not handout then
        transparent = true
      end
      update_typst_inputs()

      vim.notify("Typst Handout: " .. (handout and "AN" or "AUS"), vim.log.levels.INFO)
    end

    local function toggle_typst_transparent()
      transparent = not transparent
      update_typst_inputs()

      vim.notify("Touying-Cover: " .. (transparent and "transparent" or "unsichtbar"), vim.log.levels.INFO)
    end

    local function set_typst_maps(buf)
      vim.keymap.set("n", "<localleader>lu", toggle_typst_preview, {
        buffer = buf,
        silent = true,
        desc = "Typst-Vorschau umschalten",
      })

      vim.keymap.set("n", "<localleader>vs", stop_typst_preview, {
        buffer = buf,
        silent = true,
        desc = "Typst-Vorschau stoppen",
      })
      vim.keymap.set("n", "<localleader>vh", toggle_typst_handout, {
        buffer = buf,
        silent = true,
        desc = "Typst Handout an/aus",
      })

      vim.keymap.set("n", "<localleader>vi", toggle_typst_transparent, {
        buffer = buf,
        silent = true,
        desc = "Touying-Cover transparent/unsichtbar",
      })
      vim.keymap.set("n", "<localleader>vl", "<cmd>TypstPreviewSyncCursor<CR>", {
        buffer = buf,
        silent = true,
        desc = "Typst-Vorschau zur Cursorposition bewegen",
      })

      vim.keymap.set("n", "<localleader>ve", vim.diagnostic.open_float, {
        buffer = buf,
        silent = true,
        desc = "Typst-Fehler anzeigen",
      })
    end

    vim.api.nvim_create_autocmd("FileType", {
      pattern = "typst",
      callback = function(args)
        set_typst_maps(args.buf)
      end,
    })

    -- Beim Laden über ft ist das FileType-Ereignis für den aktuellen Buffer
    -- schon gelaufen.
    if vim.bo.filetype == "typst" then
      set_typst_maps(vim.api.nvim_get_current_buf())
    end
  end,
}
