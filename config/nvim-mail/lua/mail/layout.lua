local M = {}
local preview = require("mail.preview")
local state = { expanded = {}, rows = {}, query = nil, count_generation = 0 }

local function valid(win)
  return win and vim.api.nvim_win_is_valid(win)
    and vim.api.nvim_win_get_tabpage(win) == vim.api.nvim_get_current_tabpage()
end

local function folder_query(account, folder)
  return 'folder:"' .. account .. '/' .. folder:gsub('\\', '\\\\'):gsub('"', '\\"') .. '"'
end

local function accounts()
  local config_dir = vim.g.nmail_config_dir or vim.fn.expand("~/.config/nmail")
  local mail_dir = vim.g.nmail_mail_dir or vim.fn.expand("~/Mail")
  local file = config_dir .. "/folders"
  if vim.fn.filereadable(file) ~= 1 then return {} end
  local configured = {}
  for _, line in ipairs(vim.fn.readfile(file)) do
    if not line:match("^%s*#") then
      local fields = vim.split(line, "|", { plain = true })
      if fields[1] and fields[1]:match("^[%w_-]+$") then configured[fields[1]] = fields end
    end
  end
  local active = {}
  local account_file = config_dir .. "/accounts"
  if vim.fn.filereadable(account_file) ~= 1 then return active end
  for _, id in ipairs(vim.fn.readfile(account_file)) do
    id = vim.trim(id)
    if configured[id] and vim.fn.isdirectory(mail_dir .. "/" .. id) == 1 then
      local fields = configured[id]
      local folders, seen = {}, {}
      local function add(name)
        if name and name ~= "" and not seen[name] and not name:find('"', 1, true) then
          seen[name] = true; folders[#folders + 1] = name
        end
      end
      for i = 2, 7 do
        if fields[i] and vim.fn.isdirectory(mail_dir .. "/" .. id .. "/" .. fields[i]) == 1 then
          add(fields[i])
        end
      end
      local function scan(path, prefix)
        local handle = vim.uv.fs_scandir(path)
        if not handle then return end
        while true do
          local name, kind = vim.uv.fs_scandir_next(handle)
          if not name then break end
          if kind == "directory" and name ~= "cur" and name ~= "new" and name ~= "tmp" then
            local folder = prefix == "" and name or prefix .. "/" .. name
            add(folder)
            scan(path .. "/" .. name, folder)
          end
        end
      end
      scan(mail_dir .. "/" .. id, "")
      table.sort(folders, function(a, b)
        local priority = {}
        for i = 2, 7 do if fields[i] and fields[i] ~= "" then priority[fields[i]] = i end end
        return (priority[a] or 99) == (priority[b] or 99) and a < b
          or (priority[a] or 99) < (priority[b] or 99)
      end)
      active[#active + 1] = { id = id, inbox = fields[2], folders = folders }
    end
  end
  return active
end

local function inbox_query(list)
  local terms = {}
  for _, account in ipairs(list) do
    if account.inbox and account.inbox ~= "" then
      terms[#terms + 1] = folder_query(account.id, account.inbox)
    end
  end
  return #terms > 0 and "(" .. table.concat(terms, " or ") .. ") and not tag:archive"
    or "tag:inbox and not tag:inbox"
end

local function sidebar_buf()
  if state.sidebar_buf and vim.api.nvim_buf_is_valid(state.sidebar_buf) then return state.sidebar_buf end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buf, "Mailboxes")
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  vim.bo[buf].undofile = false
  vim.bo[buf].filetype = "nmail-sidebar"
  vim.keymap.set("n", "<CR>", M.select, { buffer = buf, desc = "Postfach öffnen" })
  vim.keymap.set("n", "<Space>", M.expand, { buffer = buf, desc = "Konto/Ordner auf- oder zuklappen" })
  vim.keymap.set("n", "r", M.refresh, { buffer = buf, desc = "Postfächer aktualisieren" })
  vim.keymap.set("n", "q", M.toggle_sidebar, { buffer = buf, desc = "Sidebar schließen" })
  state.sidebar_buf = buf
  return buf
end

local function render()
  local buf = sidebar_buf()
  local selected = state.rows[valid(state.sidebar_win) and vim.api.nvim_win_get_cursor(state.sidebar_win)[1] or 0]
  local selected_key = selected and selected.key
  local lines, rows = {}, {}
  local function row(key, text, query, count_query, expandable)
    lines[#lines + 1] = text
    rows[#lines] = { key = key, query = query, count_query = count_query, expandable = expandable }
  end
  local list = accounts()
  state.accounts = list
  row("header", "MAILBOXES")
  row("all", "All Inboxes", inbox_query(list), inbox_query(list) .. " and tag:unread")
  row("unread", "Unread", "tag:unread", "tag:unread")
  row("blank", "")
  for _, account in ipairs(list) do
    local id = account.id
    local open = state.expanded[id] == true
    row("account:" .. id, (open and "v " or "> ") .. id,
      account.inbox and folder_query(id, account.inbox),
      'path:"' .. id .. '/**" and tag:unread', true)
    if open then
      for _, folder in ipairs(account.folders) do
        local parent = folder:match("^(.+)/[^/]+$")
        local hidden = false
        while parent do
          if state.expanded[id .. "/" .. parent] == false then hidden = true; break end
          parent = parent:match("^(.+)/[^/]+$")
        end
        if not hidden then
          local children = false
          for _, candidate in ipairs(account.folders) do
            if candidate:sub(1, #folder + 1) == folder .. "/" then children = true; break end
          end
          local key = id .. "/" .. folder
          local depth = select(2, folder:gsub("/", ""))
          local name = folder:match("[^/]+$") or folder
          local marker = children and (state.expanded[key] == false and "> " or "v ") or "  "
          local q = folder_query(id, folder)
          row(key, string.rep("  ", depth + 1) .. marker .. name, q,
            q .. " and tag:unread", children)
        end
      end
    end
  end
  if #list == 0 then row("empty", "Keine Konten eingerichtet") end
  state.rows = rows
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  if selected_key and valid(state.sidebar_win) then
    for index, item in ipairs(rows) do
      if item.key == selected_key then vim.api.nvim_win_set_cursor(state.sidebar_win, { index, 0 }); break end
    end
  end
  state.count_generation = state.count_generation + 1
  local generation = state.count_generation
  for index, item in ipairs(rows) do
    if item.count_query then
      local base = lines[index]
      vim.system({ "notmuch", "count", item.count_query }, { text = true }, function(result)
        vim.schedule(function()
          if generation ~= state.count_generation or not vim.api.nvim_buf_is_valid(buf) then return end
          local count = result.code == 0 and tonumber(vim.trim(result.stdout or ""))
          if count then
            vim.bo[buf].modifiable = true
            vim.api.nvim_buf_set_lines(buf, index - 1, index, false, { base .. " (" .. count .. ")" })
            vim.bo[buf].modifiable = false
          end
        end)
      end)
    end
  end
end

function M.refresh() render() end

function M.expand()
  local row = state.rows[vim.api.nvim_win_get_cursor(0)[1]]
  if row and row.expandable then
    local key = row.key:match("^account:(.+)$") or row.key
    if row.key:match("^account:") then
      state.expanded[key] = not (state.expanded[key] == true)
    else
      if state.expanded[key] == false then
        state.expanded[key] = nil
      else
        state.expanded[key] = false
      end
    end
    render()
  end
end

local function current_thread()
  if not valid(state.list_win) then return nil end
  local buf = vim.api.nvim_win_get_buf(state.list_win)
  if vim.bo[buf].filetype ~= "notmuch-threads" then return nil end
  local line = vim.api.nvim_buf_get_lines(buf, vim.api.nvim_win_get_cursor(state.list_win)[1] - 1,
    vim.api.nvim_win_get_cursor(state.list_win)[1], false)[1] or ""
  return line:match("^thread:([^%s]+)")
end

function M.open_selected_html()
  local thread_id = current_thread()
  if not thread_id then
    vim.notify("Bitte einen Thread in der Nachrichtenliste auswählen.", vim.log.levels.WARN)
    return
  end
  local query = "thread:" .. thread_id .. " and (" .. (state.query or "tag:inbox") .. ")"
  vim.system({ "notmuch", "search", "--output=messages", "--sort=newest-first",
    "--exclude=false", query }, { text = true }, function(result)
      vim.schedule(function()
        if result.code ~= 0 then
          vim.notify("Nachricht für Browseransicht konnte nicht gefunden werden.", vim.log.levels.ERROR)
          return
        end
        local id = (result.stdout or ""):match("^id:([^\r\n]+)")
        if id then require("mail.html").open_id(id)
        else vim.notify("Keine Nachricht in diesem Thread ausgewählt.", vim.log.levels.WARN) end
      end)
    end)
end

function M.update_preview()
  if not valid(state.preview_win) then return end
  if state.preview_buf and vim.api.nvim_win_get_buf(state.preview_win) ~= state.preview_buf then
    vim.api.nvim_win_set_buf(state.preview_win, state.preview_buf)
  end
  preview.update(state.preview_buf, current_thread(), state.query or "tag:inbox")
end

function M.attach_list(buf)
  if vim.b[buf].nmail_layout_attached then return end
  vim.b[buf].nmail_layout_attached = true
  vim.keymap.set("n", "<CR>", function()
    if not current_thread() then return end
    if not valid(state.preview_win) then M.toggle_preview() end
    if not valid(state.preview_win) then return end
    local id = current_thread()
    vim.api.nvim_set_current_win(state.preview_win)
    require("notmuch").show_thread("thread:" .. id)
  end, { buffer = buf, desc = "Thread rechts öffnen" })
  local group = vim.api.nvim_create_augroup("NmailLayoutList" .. buf, { clear = true })
  vim.api.nvim_create_autocmd("CursorMoved", { group = group, buffer = buf,
    callback = function()
      if valid(state.list_win) and vim.api.nvim_win_get_buf(state.list_win) == buf then M.update_preview() end
    end })
  vim.api.nvim_buf_attach(buf, false, { on_lines = function()
    vim.schedule(function()
      if valid(state.list_win) and vim.api.nvim_win_get_buf(state.list_win) == buf then
        if state.initial_buf == buf then
          local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
          for index, line in ipairs(lines) do
            if line:match("^thread:") then
              vim.api.nvim_win_set_cursor(state.list_win, { index, 0 })
              state.initial_buf = nil
              break
            end
          end
        end
        M.update_preview()
      end
    end)
  end })
end

function M.select()
  local row = state.rows[vim.api.nvim_win_get_cursor(0)[1]]
  if not row or not row.query or not valid(state.list_win) then return end
  state.selected_account = row.key:match("^account:([%w_-]+)$") or row.key:match("^([%w_-]+)/")
  state.query = row.query
  vim.api.nvim_set_current_win(state.list_win)
  require("notmuch").search_terms(row.query)
  state.list_buf = vim.api.nvim_win_get_buf(state.list_win)
  state.initial_buf = state.list_buf
  M.attach_list(state.list_buf)
  M.update_preview()
end

function M.toggle_sidebar()
  if valid(state.sidebar_win) then
    vim.api.nvim_win_close(state.sidebar_win, true)
    state.sidebar_win = nil
    return
  end
  if not valid(state.list_win) then return end
  vim.api.nvim_set_current_win(state.list_win)
  local width = math.min(vim.g.nmail_sidebar_width or 24, math.max(16, math.floor(vim.o.columns * 0.24)))
  vim.cmd("topleft " .. width .. "vsplit")
  state.sidebar_win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(state.sidebar_win, sidebar_buf())
  vim.wo.number = false; vim.wo.relativenumber = false; vim.wo.signcolumn = "no"
  vim.wo.winfixwidth = true; vim.wo.wrap = false; vim.wo.spell = false
  render()
  vim.api.nvim_set_current_win(state.list_win)
end

function M.toggle_preview()
  if valid(state.preview_win) then
    preview.stop()
    vim.api.nvim_win_close(state.preview_win, true)
    state.preview_win = nil
    return
  end
  if not valid(state.list_win) then return end
  vim.api.nvim_set_current_win(state.list_win)
  vim.cmd("botright vsplit")
  state.preview_win = vim.api.nvim_get_current_win()
  if not state.preview_buf or not vim.api.nvim_buf_is_valid(state.preview_buf) then
    state.preview_buf = vim.api.nvim_create_buf(false, true)
    vim.bo[state.preview_buf].filetype = "nmail-preview"
    vim.keymap.set("n", "O", M.open_selected_html,
      { buffer = state.preview_buf, desc = "Vorschaunachricht im Browser öffnen" })
    vim.bo[state.preview_buf].bufhidden = "hide"
    vim.bo[state.preview_buf].swapfile = false
    vim.bo[state.preview_buf].undofile = false
    vim.bo[state.preview_buf].modifiable = false
  end
  vim.api.nvim_win_set_buf(state.preview_win, state.preview_buf)
  vim.wo.wrap = true; vim.wo.number = false; vim.wo.relativenumber = false
  local available = vim.o.columns - (valid(state.sidebar_win) and vim.api.nvim_win_get_width(state.sidebar_win) or 0)
  local width = math.max(25, math.floor(available * (vim.g.nmail_preview_ratio or 0.6)))
  vim.api.nvim_win_set_width(state.preview_win, width)
  vim.api.nvim_set_current_win(state.list_win)
  M.update_preview()
end

function M.start()
  if valid(state.list_win) then
    vim.api.nvim_set_current_win(state.list_win)
    if not valid(state.sidebar_win) then M.toggle_sidebar() end
    if not valid(state.preview_win) and vim.o.columns >= 90 then M.toggle_preview() end
    return
  end
  state.query = inbox_query(accounts())
  state.selected_account = nil
  if state.accounts == nil then
    local first = accounts()[1]
    if first then state.expanded[first.id] = true end
  end
  state.list_win = vim.api.nvim_get_current_win()
  require("notmuch").search_terms(state.query)
  state.list_buf = vim.api.nvim_win_get_buf(state.list_win)
  state.initial_buf = state.list_buf
  M.attach_list(state.list_buf)
  M.toggle_sidebar()
  if vim.o.columns >= 90 then M.toggle_preview() end
  vim.api.nvim_set_current_win(state.list_win)
end

function M.current_account()
  return state.selected_account
end

function M.setup()
  -- notmuch.nvim meldet Tag-Änderungen nicht per User-Autocmd; der kleine
  -- Adapter aktualisiert nur unsere Zähler nach den vorhandenen Aktionen.
  local tag = require("notmuch.tag")
  if not tag._nmail_layout_wrapped then
    for _, name in ipairs({ "thread_add_tag", "thread_rm_tag", "thread_toggle_tag",
      "msg_add_tag", "msg_rm_tag", "msg_toggle_tag" }) do
      local original = tag[name]
      if original then
        tag[name] = function(...)
          local result = original(...)
          if valid(state.list_win) then vim.schedule(M.refresh) end
          return result
        end
      end
    end
    tag._nmail_layout_wrapped = true
  end
  vim.api.nvim_create_user_command("MailLayout", M.start, { desc = "Dreispalten-Mailansicht öffnen" })
  vim.api.nvim_create_user_command("MailSidebarToggle", M.toggle_sidebar, { desc = "Mail-Sidebar umschalten" })
  vim.api.nvim_create_user_command("MailPreviewToggle", M.toggle_preview, { desc = "Mail-Vorschau umschalten" })
  vim.api.nvim_create_user_command("MailLayoutRefresh", function()
    render()
    if valid(state.list_win) then
      local old = vim.api.nvim_win_get_buf(state.list_win)
      vim.api.nvim_set_current_win(state.list_win)
      vim.cmd.enew()
      vim.api.nvim_buf_delete(old, { force = true })
      require("notmuch").search_terms(state.query)
      state.list_buf = vim.api.nvim_win_get_buf(state.list_win)
      state.initial_buf = state.list_buf
      M.attach_list(state.list_buf)
      M.update_preview()
    end
  end, { desc = "Mailansicht und Zähler aktualisieren" })
  vim.keymap.set("n", "<leader>mb", M.toggle_sidebar, { desc = "Mail-Sidebar umschalten" })
  vim.keymap.set("n", "<leader>mp", M.toggle_preview, { desc = "Mail-Vorschau umschalten" })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = vim.api.nvim_create_augroup("NmailLayoutWindows", { clear = true }),
    callback = function(event)
      local closed = tonumber(event.match)
      if closed == state.preview_win then preview.stop(); state.preview_win = nil end
      if closed == state.sidebar_win then state.sidebar_win = nil end
      if closed == state.list_win then preview.stop(); state.list_win = nil end
    end,
  })
end

return M
