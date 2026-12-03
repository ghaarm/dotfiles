-- nvim-cmp source for the native macOS address book via contacts-cli.
local Source = {}
Source.__index = Source
local access_notice_shown = false

function Source.new()
  return setmetatable({}, Source)
end

function Source:get_keyword_pattern()
  return [[[^,;:]*]]
end

function Source:get_position_encoding_kind()
  return "utf-8"
end

local function recipient_segment(before)
  local header = before:match("^%s*(%a+):")
  if not header or not ({ to = true, cc = true, bcc = true })[header:lower()] then
    return nil
  end
  local colon = before:find(":", 1, true)
  local tail = before:sub(colon + 1)
  local delimiter = 0
  for i = 1, #tail do
    local c = tail:sub(i, i)
    if c == "," or c == ";" then delimiter = i end
  end
  local segment = tail:sub(delimiter + 1)
  local query = vim.trim(segment)
  if #query < 2 then return nil end
  return segment, query
end

function Source:is_available()
  return vim.bo.filetype == "mail" and vim.bo.modifiable
    and not vim.api.nvim_buf_get_name(0):match("^thread:")
end

local function mailbox(name, email)
  if not email:match("^[%w!#$%%&'*+/=?^_`{|}~%.%-]+@[%w%.%-]+$") then
    return nil
  end
  name = vim.trim(name:gsub("[\r\n]", " "))
  if name == "" then return email end
  if name:find('[,;<>"\\]') then
    name = '"' .. name:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"'
  end
  return name .. " <" .. email .. ">"
end

function Source:complete(params, callback)
  local before = params.context.cursor_before_line
  local segment, query = recipient_segment(before)
  if not segment then return callback({ items = {}, isIncomplete = false }) end
  if vim.fn.executable("contacts") ~= 1 then
    if not access_notice_shown then
      access_notice_shown = true
      vim.notify("contacts-cli fehlt; Adressen können weiterhin manuell eingegeben werden.", vim.log.levels.WARN)
    end
    return callback({ items = {}, isIncomplete = false })
  end
  local row = params.context.cursor.row - 1
  local from = #before - #segment
  vim.system({ "contacts", query }, { text = true }, function(result)
    local items, seen = {}, {}
    if result.code == 0 then
      for line in (result.stdout or ""):gmatch("[^\r\n]+") do
        local email, name = line:match("^([^\t]+)\t(.*)$")
        if email and not seen[email:lower()] then
          local address = mailbox(name, email)
          if address then
            seen[email:lower()] = true
            items[#items + 1] = {
              label = address,
              filterText = " " .. name .. " " .. email,
              textEdit = {
                newText = " " .. address,
                range = {
                  start = { line = row, character = from },
                  ["end"] = { line = row, character = #before },
                },
              },
            }
          end
        end
      end
    end
    vim.schedule(function()
      if result.code ~= 0 and not access_notice_shown then
        access_notice_shown = true
        vim.notify("Kein Zugriff auf macOS-Kontakte. Bitte Kontakte-Berechtigung für die verwendete Terminal-App prüfen; manuelle Eingabe bleibt möglich.", vim.log.levels.WARN)
      end
      callback({ items = items, isIncomplete = false })
    end)
  end)
end

return Source
