local M = {}
local draft = require("notmuch.draft")
local identity = require("mail.identity")

local function safe_header(value)
  return (value or ""):gsub("[\r\n]", " ")
end

local function asset_root()
  local path = vim.fn.stdpath("data") .. "/notmuch.nvim/forward-assets"
  vim.fn.mkdir(path, "p", 448)
  return vim.uv.fs_chmod(path, 448) and path or nil
end

local function remove_assets(dir)
  local scan = vim.uv.fs_scandir(dir)
  if scan then
    while true do
      local name, kind = vim.uv.fs_scandir_next(scan)
      if not name then break end
      if kind == "file" and name ~= "." and name ~= ".." then vim.uv.fs_unlink(dir .. "/" .. name) end
    end
  end
  vim.uv.fs_rmdir(dir)
end

local function clean_orphans(root)
  local scan = vim.uv.fs_scandir(root)
  if not scan then return end
  while true do
    local name, kind = vim.uv.fs_scandir_next(scan)
    if not name then break end
    if kind == "directory" and name:match("^compose%-%d+.*$") then
      if not vim.uv.fs_stat(draft.compose_dir() .. "/" .. name .. ".eml") then
        remove_assets(root .. "/" .. name)
      end
    end
  end
end

local function write_private(path, content)
  local fd = vim.uv.fs_open(path, "wx", 384)
  if not fd then return false end
  local written = vim.uv.fs_write(fd, content, 0)
  vim.uv.fs_close(fd)
  return written == #content
end

local function sender_for(account)
  local choices = identity.account_identities(account)
  return #choices == 1 and choices[1].email or require("notmuch.config").options.from
end

local function create(message_id, attached, raw, info)
  local account, account_problem = identity.message_account(message_id)
  local subject = safe_header(info.subject)
  local title = subject:match("^[Ff][Ww][Dd]:") and subject or "Fwd: " .. subject
  local body = {}
  if attached then
    body = { "Weitergeleitete Originalnachricht als Anhang." }
  else
    body = {
      "", "---------- Forwarded message ----------",
      "From: " .. safe_header(info.from),
      "To: " .. safe_header(info.to),
      "Date: " .. safe_header(info.date),
      "Subject: " .. subject,
      "", info.body or "",
    }
  end
  local lines = {
    "From: " .. sender_for(account), "To: ", "Cc: ", "Bcc: ",
    "Subject: " .. title, "",
  }
  vim.list_extend(lines, vim.split(table.concat(body, "\n"), "\n", { plain = true }))
  local created = draft.create_compose_draft(lines)
  if not created then return end
  local root = asset_root()
  if not root then return end
  clean_orphans(root)
  local name = vim.fs.basename(created.eml_path):gsub("%.eml$", "")
  local dir = root .. "/" .. name
  if vim.fn.mkdir(dir, "p", 448) ~= 1 or not vim.uv.fs_chmod(dir, 448) then
    vim.notify("Forward-Anhänge konnten nicht privat gespeichert werden.", vim.log.levels.ERROR)
    return
  end
  local attachments = info.attachments or {}
  if attached then
    local path = dir .. "/original.eml"
    if not write_private(path, raw) then
      vim.notify("Originalnachricht konnte nicht unverändert angehängt werden.", vim.log.levels.ERROR)
      return
    end
    attachments = { path }
  else
    local moved = {}
    for _, source in ipairs(attachments) do
      local destination = dir .. "/" .. vim.fs.basename(source)
      if not vim.uv.fs_rename(source, destination) then
        vim.notify("Forward-Anhang konnte nicht gespeichert werden.", vim.log.levels.ERROR)
        return
      end
      moved[#moved + 1] = destination
    end
    attachments = moved
  end
  created.metadata.nmail_kind = attached and "forward-attached" or "forward-inline"
  created.metadata.nmail_origin_message_id = message_id
  created.metadata.nmail_account = account
  created.metadata.nmail_account_required = account_problem ~= nil
  if not draft.write_metadata(created.json_path, created.metadata)
    or not draft.save_attachments(created.json_path, attachments) then
    vim.notify("Forward-Entwurf konnte nicht gespeichert werden.", vim.log.levels.ERROR)
    return
  end
  require("notmuch.send").open_compose_draft(created.eml_path)
  require("mail.signature").apply_new(vim.api.nvim_get_current_buf(), "forward")
end

function M.open(attached)
  local id = require("notmuch.thread").get_current_message_id()
  if not id then
    vim.notify("Bitte eine Nachricht im Thread auswählen.", vim.log.levels.WARN)
    return
  end
  local python = vim.g.nmail_python or vim.fn.stdpath("data") .. "/venv/bin/python"
  if vim.fn.executable(python) ~= 1 then
    vim.notify("nmail-Renderer fehlt; Einrichtung in config/mail/README.md.", vim.log.levels.ERROR)
    return
  end
  vim.system({ "notmuch", "show", "--format=raw", "--entire-thread=false", "id:" .. id }, {}, function(result)
    if result.code ~= 0 or not result.stdout or result.stdout == "" then
      vim.schedule(function() vim.notify("Originalnachricht konnte nicht gelesen werden.", vim.log.levels.ERROR) end)
      return
    end
    vim.schedule(function()
      local raw = result.stdout
      local root = asset_root()
      if not root then return end
      local dir = vim.uv.fs_mkdtemp(root .. "/pending-XXXXXX")
      if not dir then return end
      local args = { python, vim.fn.stdpath("config") .. "/python/nmail_workflow.py", "forward-info", dir }
      if attached then args[#args + 1] = "--headers-only" end
      vim.system(args, { stdin = raw }, function(parsed)
        vim.schedule(function()
          if parsed.code ~= 0 then
            remove_assets(dir)
            vim.notify("Weiterleitung konnte nicht vorbereitet werden.", vim.log.levels.ERROR)
            return
          end
          local ok, info = pcall(vim.json.decode, parsed.stdout or "")
          if not ok or type(info) ~= "table" then remove_assets(dir); return end
          -- The parser writes only to the pending directory. Keep these files
          -- under the persistent draft asset directory after draft creation.
          create(id, attached, raw, info)
          remove_assets(dir)
        end)
      end)
    end)
  end)
end

return M
