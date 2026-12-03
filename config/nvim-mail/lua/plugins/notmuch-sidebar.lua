local function accounts()
  local config_dir = vim.g.nmail_config_dir or vim.fn.expand("~/.config/nmail")
  local file = config_dir .. "/folders"
  local result = {}
  local active_file = config_dir .. "/accounts"
  if vim.fn.filereadable(file) ~= 1 or vim.fn.filereadable(active_file) ~= 1 then
    return result
  end
  local active = {}
  for _, id in ipairs(vim.fn.readfile(active_file)) do active[vim.trim(id)] = true end
  for _, line in ipairs(vim.fn.readfile(file)) do
    local fields = vim.split(line, "|", { plain = true })
    local id = fields[1]
    if id and active[id] and id:match("^[%w_-]+$")
      and vim.fn.isdirectory((vim.g.nmail_mail_dir or vim.fn.expand("~/Mail")) .. "/" .. id) == 1 then
      local account = { name = id, root = id }
      for index, key in ipairs({ "inbox", "sent", "drafts", "archive", "trash", "junk" }) do
        if fields[index + 1] and fields[index + 1] ~= "" then
          account[key] = { fields[index + 1] }
        elseif key ~= "inbox" then
          account[key] = false
        end
      end
      if account.inbox then
        result[#result + 1] = account
      end
    end
  end
  return result
end

return {
  "miksa234/notmuch-sidebar.nvim",
  commit = "ed43a31e135bad199f6013b07e20d6f02244e627",
  lazy = false,
  dependencies = { "yousefakbar/notmuch.nvim" },
  config = function()
    require("notmuch-sidebar").setup({
      accounts = accounts(),
      views = {
        { key = "inbox", label = "Inbox" },
        { key = "unread", label = "Ungelesen" },
        { key = "sent", label = "Sent" },
        { key = "archive", label = "Archive" },
        { key = "trash", label = "Trash" },
        { key = "junk", label = "Spam/Junk" },
      },
      sidebar = { auto_open = false, position = "left", width = vim.g.nmail_sidebar_width or 24 },
      unread = { show_count = true, show_global_when_no_account = true },
      -- Die Plugin-Defaults würden <leader>ma/ms/mu des Mailprofils überschreiben.
      keymaps = { toggle = false, archive = false, sent = false, trash = false,
        junk = false, unread = false, flagged = false },
    })
    require("mail.layout").setup()
  end,
}
