local M = {}
local draft = require("notmuch.draft")
local attach = require("notmuch.attach")
local identity = require("mail.identity")
local sending = {}

local function draft_metadata(buf)
  local path = vim.b[buf].notmuch_draft_json_path
  if not path then return nil end
  return draft.read_metadata(path), path
end

local function fields(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local headers, body = require("notmuch.mime").get_msg_attributes(lines)
  local normalized = {}
  for key, value in pairs(headers) do
    local canonical = ({ from = "From", to = "To", cc = "Cc", bcc = "Bcc",
      subject = "Subject", ["in-reply-to"] = "In-Reply-To", references = "References" })[key:lower()]
    if not canonical then return nil, "Unbekannter Header: " .. key end
    if normalized[canonical] then return nil, "Doppelter Header: " .. canonical end
    normalized[canonical] = value
  end
  if body[1] == "" then table.remove(body, 1) end
  return normalized, table.concat(body, "\n")
end

local function size_label(path)
  local stat = vim.uv.fs_stat(path)
  if not stat or stat.type ~= "file" then return "fehlt" end
  if stat.size < 1024 then return stat.size .. " B" end
  return string.format("%.1f KiB", stat.size / 1024)
end

local function change_from(buf, selected)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local changed = false
  for index, line in ipairs(lines) do
    if line == "" then break end
    if line:match("^[Ff]rom:") then
      local old = line:match("^[Ff]rom:%s*(.*)$") or ""
      local name = old:match("^(.-)%s*<[^<>]+>%s*$")
      local value = name and vim.trim(name) ~= "" and (name .. " <" .. selected.email .. ">") or selected.email
      vim.api.nvim_buf_set_lines(buf, index - 1, index, false, { "From: " .. value })
      changed = true
      break
    end
  end
  if not changed then return false end
  local metadata, path = draft_metadata(buf)
  if metadata then
    metadata.nmail_account = selected.account
    metadata.nmail_smtp = selected.smtp
    metadata.nmail_account_required = false
    draft.write_metadata(path, metadata)
  end
  require("mail.signature").identity_changed(buf, selected)
  return true
end

function M.use_account(buf, account)
  local metadata, path = draft_metadata(buf)
  if not metadata then return end
  if account then
    local choices = identity.account_identities(account)
    local headers = fields(buf)
    local current = headers and identity.resolve(headers.From)
    if current and current.account == account then
      metadata.nmail_account = account
      metadata.nmail_smtp = current.smtp
      draft.write_metadata(path, metadata)
    elseif #choices == 1 then
      change_from(buf, choices[1])
    else
      metadata.nmail_account = account
      draft.write_metadata(path, metadata)
    end
  else
    local headers = fields(buf)
    local selected = headers and identity.resolve(headers.From)
    if selected then
      metadata.nmail_account = selected.account
      metadata.nmail_smtp = selected.smtp
      draft.write_metadata(path, metadata)
    end
  end
end

local function snapshot(buf)
  local headers, body = fields(buf)
  if not headers then return nil, body end
  local metadata = draft_metadata(buf)
  if not metadata then return nil, "Entwurfsmetadaten fehlen." end
  local attachments = attach.prepare_send(buf)
  if not attachments then return nil, "Anhänge konnten nicht gespeichert werden." end
  local selected = identity.resolve(headers.From)
  local account = metadata.nmail_account
  local format = metadata.nmail_format or "plain"
  return { headers = headers, body = body, attachments = attachments,
    format = format, identity = selected, account = account,
    account_required = metadata.nmail_account_required == true }
end

local function validate(info)
  if not info.headers.From or info.headers.From == "" then return "Absender fehlt." end
  if not info.headers.To or info.headers.To == "" then
    if not info.headers.Cc or info.headers.Cc == "" then
      if not info.headers.Bcc or info.headers.Bcc == "" then return "Empfänger fehlt." end
    end
  end
  if not info.identity then return "Absender passt zu keinem eindeutigen SMTP-Konto." end
  if info.account_required then return "Empfangskonto ist mehrdeutig; bitte Identität mit i bewusst wählen." end
  if info.account and info.account ~= info.identity.account then return "Absender und Empfangskonto widersprechen sich." end
  local folders = identity.folders(info.identity.account)
  if not folders or not folders.sent or folders.sent == "" then return "Gesendet-Ordner für dieses Konto fehlt." end
  for _, path in ipairs(info.attachments) do
    local stat = vim.uv.fs_stat(path)
    if not stat or stat.type ~= "file" then return "Anhang fehlt oder ist nicht lesbar: " .. vim.fs.basename(path) end
    local fd = vim.uv.fs_open(path, "r", 0)
    if not fd then return "Anhang ist nicht lesbar: " .. vim.fs.basename(path) end
    vim.uv.fs_close(fd)
  end
  return nil
end

local function warnings(info)
  if not info.headers.Subject or vim.trim(info.headers.Subject) == "" then
    if vim.fn.confirm("Ohne Betreff senden?", "&Ja\n&Nein", 2) ~= 1 then return false end
  end
  if #info.attachments == 0 then
    local own = {}
    for line in info.body:gmatch("[^\n]+") do
      if line:match("^%-%- ?$") then break end
      if not line:match("^%s*>") then own[#own + 1] = line end
    end
    if table.concat(own, " "):lower():match("%f[%a]anbei%f[%A]")
      or table.concat(own, " "):lower():match("im%s+anhang")
      or table.concat(own, " "):lower():match("%f[%a]attached%f[%A]")
      or table.concat(own, " "):lower():match("%f[%a]attachment%f[%A]") then
      if vim.fn.confirm("Text erwähnt einen Anhang, aber keiner ist angefügt. Trotzdem senden?",
        "&Ja\n&Nein", 2) ~= 1 then return false end
    end
  end
  return true
end

local function build(info, callback)
  local python = vim.g.nmail_python or vim.fn.stdpath("data") .. "/venv/bin/python"
  if vim.fn.executable(python) ~= 1 then
    vim.notify("nmail-Renderer fehlt; Einrichtung in config/mail/README.md.", vim.log.levels.ERROR)
    return callback(nil)
  end
  vim.system({ python, vim.fn.stdpath("config") .. "/python/nmail_workflow.py", "build-send" },
    { stdin = vim.json.encode({ headers = info.headers, body = info.body,
      format = info.format, attachments = info.attachments }) }, function(result)
      vim.schedule(function()
        if result.code ~= 0 or not result.stdout or result.stdout == "" then
          vim.notify("MIME-Nachricht konnte nicht erzeugt werden: " .. vim.trim(result.stderr or ""), vim.log.levels.ERROR)
          return callback(nil)
        end
        callback(result.stdout)
      end)
    end)
end

local function private_send_file(raw)
  local dir = vim.fn.stdpath("cache") .. "/nmail-send"
  vim.fn.mkdir(dir, "p", 448)
  if not vim.uv.fs_chmod(dir, 448) then return nil end
  local fd, path = vim.uv.fs_mkstemp(dir .. "/message-XXXXXX")
  if not fd then return nil end
  local written = vim.uv.fs_write(fd, raw, 0)
  vim.uv.fs_close(fd)
  if written ~= #raw then vim.uv.fs_unlink(path); return nil end
  return path
end

local function sent_copy(info, raw)
  local folders = identity.folders(info.identity.account)
  local folder = info.identity.account .. "/" .. folders.sent
  vim.system({ "notmuch", "insert", "--folder=" .. folder, "+sent", "-inbox", "-unread", "-new" },
    { stdin = raw }, function(result)
      vim.schedule(function()
        if result.code ~= 0 then
          vim.notify("SMTP-Versand erfolgreich, aber lokale Sent-Ablage fehlgeschlagen. Bitte nicht erneut senden.", vim.log.levels.ERROR)
        else
          require("mail.layout").refresh()
        end
      end)
    end)
end

function M.send(buf)
  if sending[buf] then return end
  local info, err = snapshot(buf)
  if not info then vim.notify(err, vim.log.levels.ERROR); return end
  local invalid = validate(info)
  if invalid then vim.notify(invalid, vim.log.levels.ERROR); return end
  if not warnings(info) then return end
  if vim.fn.confirm("Diese Nachricht jetzt senden?", "&Ja\n&Nein", 2) ~= 1 then return end
  sending[buf] = true
  vim.api.nvim_buf_call(buf, function() vim.cmd("silent! write") end)
  build(info, function(raw)
    if not raw then sending[buf] = nil; return end
    local filename = private_send_file(raw)
    if not filename then
      sending[buf] = nil
      vim.notify("Private Versanddatei konnte nicht angelegt werden.", vim.log.levels.ERROR)
      return
    end
    local started = require("notmuch.send").sendmail(filename, {
      on_success = function()
        vim.uv.fs_unlink(filename)
        draft.mark_sent(vim.b[buf].notmuch_draft_json_path)
        sent_copy(info, raw)
      end,
      on_failure = function()
        vim.uv.fs_unlink(filename)
        sending[buf] = nil
        vim.notify("Versand fehlgeschlagen; der Entwurf bleibt erhalten.", vim.log.levels.ERROR)
      end,
    })
    if not started then
      vim.uv.fs_unlink(filename)
      sending[buf] = nil
    end
  end)
end

function M.review(buf)
  if sending[buf] then
    vim.notify("Versand läuft bereits.", vim.log.levels.WARN)
    return
  end
  local info, err = snapshot(buf)
  if not info then vim.notify(err, vim.log.levels.ERROR); return end
  local width = math.min(math.max(62, math.floor(vim.o.columns * 0.7)), vim.o.columns - 2)
  local lines = {
    "VERSANDPRÜFUNG", "", "From: " .. (info.headers.From or ""),
    "Konto: " .. (info.identity and info.identity.account or "ungeklärt"),
    "SMTP: " .. (info.identity and info.identity.smtp or "ungeklärt"),
    "To: " .. (info.headers.To or ""), "Cc: " .. (info.headers.Cc or ""),
    "Bcc: " .. (info.headers.Bcc or ""), "Subject: " .. (info.headers.Subject or ""),
    "Format: " .. (info.format == "markdown" and "Plain Text + HTML (Markdown)" or "Plain Text"),
    "", "Anhänge:",
  }
  for _, path in ipairs(info.attachments) do
    lines[#lines + 1] = "  " .. vim.fs.basename(path) .. " (" .. size_label(path) .. ")"
  end
  if #info.attachments == 0 then lines[#lines + 1] = "  Keine" end
  lines[#lines + 1] = ""
  lines[#lines + 1] = "s Senden · e Bearbeiten · a Anhänge · i Identität · f Format"
  lines[#lines + 1] = "p Finale Vorschau · d Entwurf speichern · q Schließen"
  local review_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[review_buf].bufhidden = "wipe"
  vim.bo[review_buf].modifiable = true
  vim.api.nvim_buf_set_lines(review_buf, 0, -1, false, lines)
  vim.bo[review_buf].modifiable = false
  local height = math.min(#lines, vim.o.lines - 4)
  local win = vim.api.nvim_open_win(review_buf, true, {
    relative = "editor", width = width, height = height,
    row = math.max(1, math.floor((vim.o.lines - height) / 2)),
    col = math.max(1, math.floor((vim.o.columns - width) / 2)),
    border = "rounded", style = "minimal",
  })
  local preview_generation = 0
  local function close()
    preview_generation = preview_generation + 1
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
  end
  local function map(lhs, callback, desc)
    vim.keymap.set("n", lhs, callback, { buffer = review_buf, desc = desc })
  end
  map("q", close, "Versandprüfung schließen")
  map("e", close, "Entwurf bearbeiten")
  map("d", function()
    close()
    vim.api.nvim_buf_call(buf, function() vim.cmd("write") end)
  end, "Entwurf speichern")
  map("a", function()
    close()
    require("notmuch.attach").open_scratch(buf)
  end, "Anhänge bearbeiten")
  map("f", function()
    local metadata, path = draft_metadata(buf)
    if not metadata then return end
    metadata.nmail_format = (metadata.nmail_format or "plain") == "plain" and "markdown" or "plain"
    if draft.write_metadata(path, metadata) then close(); M.review(buf) end
  end, "Nachrichtenformat wechseln")
  map("i", function()
    local choices = {}
    for _, item in ipairs(identity.identities()) do
      local selected = identity.resolve(item.email)
      local duplicate = false
      for _, present in ipairs(choices) do
        if present.account == item.account and present.email == item.email then duplicate = true; break end
      end
      if selected and not duplicate then choices[#choices + 1] = selected end
    end
    vim.ui.select(choices, {
      prompt = "Absenderidentität wählen:",
      format_item = function(item) return item.account .. " / " .. item.smtp .. ": " .. item.email end,
    }, function(choice)
      if choice and change_from(buf, choice) then close(); M.review(buf) end
    end)
  end, "Absenderidentität wählen")
  map("p", function()
    local invalid = validate(info)
    if invalid then vim.notify(invalid, vim.log.levels.ERROR); return end
    preview_generation = preview_generation + 1
    local request = preview_generation
    build(info, function(raw)
      if raw and request == preview_generation and vim.api.nvim_win_is_valid(win) then
        require("mail.html").open_raw(raw, "draft")
      end
    end)
  end, "Finale Versandvorschau")
  map("s", function() close(); M.send(buf) end, "Nach Prüfung senden")
end

function M.setup(buf)
  vim.schedule(function()
    if not vim.api.nvim_buf_is_valid(buf) or not vim.b[buf].notmuch_draft_json_path then return end
    vim.keymap.set("n", "<C-g><C-g>", function() M.review(buf) end,
      { buffer = buf, desc = "Versand prüfen" })
    vim.api.nvim_buf_create_user_command(buf, "MailReview", function() M.review(buf) end,
      { desc = "Versandprüfung öffnen" })
    require("mail.live").setup(buf)
    require("mail.templates").setup(buf)
  end)
end

return M
