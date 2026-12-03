local M = {}

local function config_dir()
  return vim.g.nmail_config_dir or vim.fn.expand("~/.config/nmail")
end

local function msmtp_file()
  return vim.g.nmail_msmtp_config or vim.fn.expand("~/.config/msmtp/config")
end

local function configured_accounts()
  local active = {}
  local path = config_dir() .. "/accounts"
  if vim.fn.filereadable(path) ~= 1 then return active end
  for _, line in ipairs(vim.fn.readfile(path)) do
    local id = vim.trim(line)
    if id:match("^[%w_-]+$") then active[id] = true end
  end
  return active
end

function M.address(value)
  if type(value) ~= "string" or value:find("[\r\n]") then return nil end
  return (value:match("<([^<>]+)>") or vim.trim(value)):lower()
end

function M.identities()
  local path = msmtp_file()
  if vim.fn.filereadable(path) ~= 1 then return {} end
  local active = configured_accounts()
  local current, entries = nil, {}
  for _, line in ipairs(vim.fn.readfile(path)) do
    line = vim.trim(line)
    if not line:match("^#") then
      local name, parent = line:match("^account%s+([%w_-]+)%s*:%s*([%w_-]+)")
      name = name or line:match("^account%s+([%w_-]+)%s*$")
      if name then
        current = name
        entries[name] = { name = name, parent = parent }
      elseif current then
        local from = line:match("^from%s+(.+)$")
        if from then entries[current].email = vim.trim(from):lower() end
      end
    end
  end
  local identities = {}
  for name, entry in pairs(entries) do
    local account = active[name] and name or (entry.parent and active[entry.parent] and entry.parent)
    if account and entry.email and entry.email:match("^[%w!#$%%&'*+/=?^_`{|}~%.%-]+@[%w%.%-]+$") then
      identities[#identities + 1] = { account = account, smtp = name, email = entry.email }
    end
  end
  table.sort(identities, function(a, b) return a.account == b.account and a.smtp < b.smtp or a.account < b.account end)
  return identities
end

function M.resolve(from)
  local email = M.address(from)
  if not email then return nil end
  local path = msmtp_file()
  if vim.fn.filereadable(path) ~= 1 then return nil end
  local by_name, account
  for _, item in ipairs(M.identities()) do
    if item.email == email then
      if account and account ~= item.account then return nil end
      account = item.account
      by_name = by_name or {}
      by_name[item.smtp] = item
    end
  end
  if not by_name then return nil end
  local current, first
  for _, line in ipairs(vim.fn.readfile(path)) do
    current = line:match("^%s*account%s+([%w_-]+)") or current
    local configured = line:match("^%s*from%s+([^#%s]+)")
    if configured and configured:lower() == email then
      if not by_name[current] then return nil end
      first = first or by_name[current]
    end
  end
  return first
end

function M.account_identities(account)
  local result, seen = {}, {}
  for _, item in ipairs(M.identities()) do
    if item.account == account and not seen[item.email] then
      seen[item.email] = true
      local selected = M.resolve(item.email)
      if selected then result[#result + 1] = selected end
    end
  end
  return result
end

function M.message_account(message_id)
  local mail_dir = vim.g.nmail_mail_dir or vim.fn.expand("~/Mail")
  local result = vim.system({ "notmuch", "search", "--output=files", "id:" .. message_id }, { text = true }):wait()
  if result.code ~= 0 then return nil, "unknown" end
  local found = {}
  for path in (result.stdout or ""):gmatch("[^\r\n]+") do
    local account = path:match("^" .. vim.pesc(mail_dir) .. "/([%w_-]+)/")
    if account then found[account] = true end
  end
  local selected
  for account in pairs(found) do
    if selected then return nil, "ambiguous" end
    selected = account
  end
  return selected, selected and nil or "unknown"
end

function M.folders(account)
  local path = config_dir() .. "/folders"
  if vim.fn.filereadable(path) ~= 1 then return nil end
  for _, line in ipairs(vim.fn.readfile(path)) do
    local fields = vim.split(line, "|", { plain = true })
    if fields[1] == account then
      return { inbox = fields[2], sent = fields[3], drafts = fields[4],
        archive = fields[5], trash = fields[6], spam = fields[7] }
    end
  end
end

return M
