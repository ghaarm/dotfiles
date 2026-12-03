local M = {}
local draft = require("notmuch.draft")
local identity = require("mail.identity")

local function signature_lines(selected)
  if not selected then return nil end
  local root = (vim.g.nmail_config_dir or vim.fn.expand("~/.config/nmail")) .. "/signatures"
  for _, name in ipairs({ selected.smtp, selected.account }) do
    local path = root .. "/" .. name .. ".txt"
    if vim.fn.filereadable(path) == 1 then
      local lines = vim.fn.readfile(path)
      if #lines > 0 then return lines end
    end
  end
end

local function metadata(buf)
  local path = vim.b[buf].notmuch_draft_json_path
  if not path then return nil end
  return draft.read_metadata(path), path
end

local function current_identity(buf)
  for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    if line == "" then break end
    local value = line:match("^[Ff]rom:%s*(.*)$")
    if value then return identity.resolve(value) end
  end
end

function M.apply_new(buf, kind)
  local saved, path = metadata(buf)
  if not saved or saved.nmail_signature_text then return end
  local selected = current_identity(buf)
  local signature = signature_lines(selected)
  if not signature then return end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local separator
  for index, line in ipairs(lines) do if line == "" then separator = index; break end end
  if not separator then return end
  local insert_at = (kind == "compose") and #lines or separator
  local addition = { "" }
  vim.list_extend(addition, signature)
  if kind ~= "compose" then addition[#addition + 1] = "" end
  vim.api.nvim_buf_set_lines(buf, insert_at, insert_at, false, addition)
  saved.nmail_signature_text = table.concat(signature, "\n")
  saved.nmail_signature_identity = selected.smtp
  draft.write_metadata(path, saved)
end

function M.identity_changed(buf, selected)
  local saved, path = metadata(buf)
  if not saved or not saved.nmail_signature_text then return end
  if saved.nmail_signature_identity == selected.smtp then return end
  local previous = vim.split(saved.nmail_signature_text, "\n", { plain = true })
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local positions = {}
  for index = 1, #lines - #previous + 1 do
    local same = true
    for offset, line in ipairs(previous) do
      if lines[index + offset - 1] ~= line then same = false; break end
    end
    if same then positions[#positions + 1] = index end
  end
  if #positions ~= 1 then
    vim.notify("Manuell geänderte Signatur bleibt beim Kontowechsel erhalten.", vim.log.levels.INFO)
    return
  end
  local replacement = signature_lines(selected) or {}
  local start = positions[1] - 1
  vim.api.nvim_buf_set_lines(buf, start, start + #previous, false, replacement)
  saved.nmail_signature_text = #replacement > 0 and table.concat(replacement, "\n") or nil
  saved.nmail_signature_identity = selected.smtp
  draft.write_metadata(path, saved)
end

return M
