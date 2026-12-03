local M = {}
local draft = require("notmuch.draft")
local send = require("notmuch.send")
local thread = require("notmuch.thread")
local identity = require("mail.identity")

local function without_bcc(lines)
  local cleaned, in_headers, skip_folded = {}, true, false
  for _, line in ipairs(lines) do
    if in_headers and line == "" then in_headers = false end
    if in_headers and line:match("^[Bb][Cc][Cc]:") then
      skip_folded = true
    elseif in_headers and skip_folded and line:match("^[ \t]") then
      -- A continuation of the removed Bcc header.
    else
      cleaned[#cleaned + 1] = line
      skip_folded = false
    end
  end
  return cleaned
end

local function generate(message_id, mode)
  local result = vim.system({ "notmuch", "reply", "--reply-to=" .. mode, "id:" .. message_id },
    { text = true }):wait()
  if result.code ~= 0 or not result.stdout or result.stdout == "" then
    vim.notify("Antwortvorlage konnte nicht erstellt werden.", vim.log.levels.ERROR)
    return
  end
  local lines = without_bcc(vim.split(result.stdout:gsub("\n$", ""), "\n", { plain = true }))
  local account, account_problem = identity.message_account(message_id)
  if account then
    local choices = identity.account_identities(account)
    local present = lines[1] and identity.resolve(lines[1]:match("^[Ff]rom:%s*(.*)$"))
    local selected = present and present.account == account and present or (#choices == 1 and choices[1] or nil)
    if selected then
      for index, line in ipairs(lines) do
        if line == "" then break end
        if line:match("^[Ff]rom:") then
          local value = line:match("^[Ff]rom:%s*(.*)$") or ""
          local name = value:match("^(.-)%s*<[^<>]+>%s*$")
          lines[index] = "From: " .. (name and vim.trim(name) ~= "" and name .. " <" .. selected.email .. ">" or selected.email)
          break
        end
      end
    end
  end
  local created = draft.create_reply_draft(message_id, lines)
  if not created then return end
  created.metadata.nmail_reply_mode = mode
  created.metadata.nmail_account = account
  created.metadata.nmail_account_required = account_problem ~= nil
  if not draft.write_metadata(created.json_path, created.metadata) then return end
  send.open_reply_draft(created.eml_path)
  require("mail.signature").apply_new(vim.api.nvim_get_current_buf(), "reply")
end

function M.open(mode)
  local message_id = thread.get_current_message_id()
  if not message_id then
    vim.notify("Bitte eine Nachricht im Thread auswählen.", vim.log.levels.WARN)
    return
  end
  local matching = {}
  for _, item in ipairs(draft.list_reply_drafts(message_id) or {}) do
    local saved_mode = item.metadata.nmail_reply_mode or "all"
    if saved_mode == mode then matching[#matching + 1] = item end
  end
  if #matching == 0 then return generate(message_id, mode) end
  local choices = { { label = "Neuer Entwurf", path = nil } }
  for _, item in ipairs(matching) do
    choices[#choices + 1] = {
      label = (item.subject or "Antwort") .. " · " .. (item.metadata.updated_at or ""),
      path = item.eml_path,
    }
  end
  vim.ui.select(choices, {
    prompt = mode == "sender" and "Nur dem Absender antworten" or "Allen antworten",
    format_item = function(item) return item.label end,
  }, function(choice)
    if not choice then return end
    if choice.path then send.open_reply_draft(choice.path) else generate(message_id, mode) end
  end)
end

return M
