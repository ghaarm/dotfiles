return {
  "yousefakbar/notmuch.nvim",
  tag = "v0.5.0",
  cmd = { "Inbox", "Notmuch", "NmSearch", "ComposeMail", "NotmuchDrafts" },
  opts = {
    notmuch_db_path = vim.g.nmail_mail_dir or vim.fn.expand("~/Mail"),
    -- Das Plugin hängt selbst `notmuch new` an; deshalb holt dieser Modus nur ab.
    maildir_sync_cmd = vim.fn.expand("~/.local/bin/nmail-sync") .. " --fetch-only",
    sync = { sync_mode = "background" },
    send = { send_mode = "terminal" },
    render_html_body = true,
    attach = {
      incoming = {
        cache_dir = vim.fn.stdpath("cache") .. "/notmuch.nvim/attachments",
        open = {
          rules = {
            replace = {
              system = {
                name = "system",
                match = function(att)
                  local ext = (att.part and att.part.ext or ""):lower()
                  return ({ pdf = true, png = true, jpg = true, jpeg = true,
                    gif = true, webp = true, heic = true })[ext] == true
                end,
                command = { "/usr/bin/open", "$path" },
                detach = true,
                fallback = "Diesen Dateityp bitte erst speichern und prüfen.",
              },
            },
          },
        },
      },
    },
    drafts = {
      folder = vim.fn.stdpath("data") .. "/notmuch.nvim/drafts",
      delete_sent = false,
    },
    queries = {
      { name = "Posteingang", query = "tag:inbox" },
      { name = "Ungelesen", query = "tag:unread" },
      { name = "Gesendet", query = "tag:sent" },
      { name = "Entwürfe", query = "tag:draft" },
      { name = "Archiv", query = "tag:archive" },
    },
  },
  config = function(_, opts)
    require("notmuch").setup(opts)
    local send = require("notmuch.send")
    if not send._nmail_account_wrapped then
      local original_compose = send.compose
      send.compose = function(...)
        local account = require("mail.layout").current_account()
        original_compose(...)
        local buf = vim.api.nvim_get_current_buf()
        if vim.b[buf].notmuch_draft_json_path then
          require("mail.compose").use_account(buf, account)
          require("mail.signature").apply_new(buf, "compose")
        end
      end
      send._nmail_account_wrapped = true
    end

    vim.api.nvim_create_user_command("MailAccountInbox", function(arg)
      if not arg.args:match("^[a-zA-Z0-9_-]+$") then
        vim.notify("Konto-ID aus ~/.config/nmail/accounts angeben", vim.log.levels.WARN)
        return
      end
      local mappings = vim.fn.expand("~/.config/nmail/folders")
      if vim.fn.filereadable(mappings) ~= 1 then
        vim.notify("Ordnerzuordnung fehlt: " .. mappings, vim.log.levels.WARN)
        return
      end
      for _, line in ipairs(vim.fn.readfile(mappings)) do
        local account, inbox = line:match("^([^|]+)|([^|]+)")
        if account == arg.args and inbox and not inbox:find('"', 1, true) then
          require("notmuch").search_terms('folder:"' .. account .. '/' .. inbox .. '"')
          return
        end
      end
      vim.notify("Posteingangsordner für " .. arg.args .. " fehlt", vim.log.levels.WARN)
    end, { nargs = 1, desc = "Posteingang eines lokalen Kontos" })

    vim.api.nvim_create_user_command("MailSync", function()
      vim.notify("Mail-Sync gestartet", vim.log.levels.INFO)
      vim.system({ vim.fn.expand("~/.local/bin/nmail-sync") }, { text = true }, function(result)
        vim.schedule(function()
          local msg = vim.trim(result.stdout or "")
          if result.code ~= 0 then
            msg = vim.trim((result.stderr or "") .. " " .. msg)
          end
          vim.notify(msg ~= "" and msg or "Mail-Sync beendet", result.code == 0 and vim.log.levels.INFO or vim.log.levels.ERROR)
          if result.code == 0 then require("mail.layout").refresh() end
        end)
      end)
    end, { desc = "Konten synchronisieren und Notmuch aktualisieren" })

    vim.api.nvim_create_user_command("MailSyncStatus", function()
      vim.system({ vim.fn.expand("~/.local/bin/nmail-sync"), "--status" }, { text = true }, function(result)
        vim.schedule(function()
          vim.notify(vim.trim(result.stdout or result.stderr or ""), vim.log.levels.INFO)
        end)
      end)
    end, { desc = "Letzten Mail-Sync anzeigen" })

    local map = vim.keymap.set
    map("n", "<leader>mi", "<cmd>Inbox<cr>", { desc = "Unified Inbox" })
    map("n", "<leader>ma", function()
      vim.ui.input({ prompt = "Konto-ID: " }, function(id)
        if id and id:match("^[a-zA-Z0-9_-]+$") then
          vim.cmd.MailAccountInbox(id)
        elseif id and id ~= "" then
          vim.notify("Ungültige Konto-ID", vim.log.levels.WARN)
        end
      end)
    end, { desc = "Konto-Posteingang" })
    map("n", "<leader>mn", "<cmd>Notmuch<cr>", { desc = "Mail-Übersicht" })
    map("n", "<leader>mu", "<cmd>NmSearch tag:unread<cr>", { desc = "Ungelesene Mail" })
    map("n", "<leader>mg", "<cmd>NmSearch tag:sent<cr>", { desc = "Gesendete Mail" })
    map("n", "<leader>md", "<cmd>NotmuchDrafts<cr>", { desc = "Mail-Entwürfe" })
    map("n", "<leader>mc", "<cmd>ComposeMail<cr>", { desc = "Neue Mail" })
    map("n", "<leader>ms", "<cmd>MailSync<cr>", { desc = "Mail synchronisieren" })
    map("n", "<leader>mS", "<cmd>MailSyncStatus<cr>", { desc = "Sync-Status" })
  end,
}
