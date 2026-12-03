local M = {}
local draft = require("notmuch.draft")

local function entries(buf)
  local metadata = draft.read_metadata(vim.b[buf].notmuch_draft_json_path)
  local root = (vim.g.nmail_config_dir or vim.fn.expand("~/.config/nmail")) .. "/templates"
  local dirs = { { path = root, label = "Global" } }
  if metadata and metadata.nmail_account then
    dirs[#dirs + 1] = { path = root .. "/" .. metadata.nmail_account, label = metadata.nmail_account }
  end
  local results = {}
  for _, dir in ipairs(dirs) do
    local scan = vim.uv.fs_scandir(dir.path)
    if scan then
      while true do
        local name, kind = vim.uv.fs_scandir_next(scan)
        if not name then break end
        if kind == "file" and name:match("^[%w_.-]+%.mail$") then
          results[#results + 1] = { path = dir.path .. "/" .. name, label = dir.label .. ": " .. name:gsub("%.mail$", "") }
        end
      end
    end
  end
  table.sort(results, function(a, b) return a.label < b.label end)
  return results
end

local function parse(path)
  local lines = vim.fn.readfile(path)
  local subject
  if lines[1] and lines[1]:match("^[Ss]ubject:%s*") then
    subject = lines[1]:match("^[Ss]ubject:%s*(.*)$")
    table.remove(lines, 1)
    if lines[1] == "" then table.remove(lines, 1) end
  end
  if subject and subject:find("[\r\n]") then return nil end
  return { subject = subject, body = table.concat(lines, "\n") }
end

local function signature_from(lines, metadata)
  if not metadata.nmail_signature_text then return nil end
  local signature = vim.split(metadata.nmail_signature_text, "\n", { plain = true })
  for index = 1, #lines - #signature + 1 do
    local same = true
    for offset, value in ipairs(signature) do
      if lines[index + offset - 1] ~= value then same = false; break end
    end
    if same then return signature end
  end
end

function M.apply(buf, path)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  local template = parse(path)
  if not template then return end
  local metadata = draft.read_metadata(vim.b[buf].notmuch_draft_json_path)
  if not metadata then return end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local separator
  for index, line in ipairs(lines) do if line == "" then separator = index; break end end
  if not separator then return end
  local existing = vim.list_slice(lines, separator + 1)
  local signature = signature_from(existing, metadata)
  local current = table.concat(existing, "\n")
  if signature then current = current:gsub(vim.pesc(table.concat(signature, "\n")), "") end
  if vim.trim(current) ~= "" and not current:match('^Message body goes here%.') then
    if vim.fn.confirm("Vorhandenen Nachrichtentext durch das Template ersetzen?", "&Ja\n&Nein", 2) ~= 1 then return end
  end
  if template.subject then
    for index, line in ipairs(lines) do
      if line == "" then break end
      if line:match("^[Ss]ubject:") then
        vim.api.nvim_buf_set_lines(buf, index - 1, index, false, { "Subject: " .. template.subject })
        break
      end
    end
  end
  local replacement = {}
  if template.body:find("${", 1, true) then
    replacement[1] = ""
  else
    replacement = vim.split(template.body, "\n", { plain = true })
  end
  if signature then
    replacement[#replacement + 1] = ""
    vim.list_extend(replacement, signature)
  end
  vim.api.nvim_buf_set_lines(buf, separator, -1, false, replacement)
  if template.body:find("${", 1, true) then
    local win = vim.fn.bufwinid(buf)
    if win ~= -1 then
      vim.api.nvim_set_current_win(win)
      vim.api.nvim_win_set_cursor(win, { separator + 1, 0 })
      local ls = require("luasnip")
      ls.snip_expand(ls.parser.parse_snippet("nmail_template", template.body))
    end
  end
end

function M.select(buf)
  local choices = entries(buf)
  if #choices == 0 then
    vim.notify("Keine Mail-Templates in ~/.config/nmail/templates vorhanden.", vim.log.levels.INFO)
    return
  end
  require("lazy").load({ plugins = { "telescope.nvim" } })
  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local sorters = require("telescope.sorters")
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")
  pickers.new({}, {
    prompt_title = "Mail-Template",
    finder = finders.new_table({ results = choices, entry_maker = function(item)
      return { value = item.path, display = item.label, ordinal = item.label }
    end }),
    sorter = sorters.get_generic_fuzzy_sorter(),
    attach_mappings = function(prompt_buf)
      actions.select_default:replace(function()
        local selected = action_state.get_selected_entry()
        actions.close(prompt_buf)
        if selected then M.apply(buf, selected.value) end
      end)
      return true
    end,
  }):find()
end

function M.setup(buf)
  vim.api.nvim_buf_create_user_command(buf, "MailTemplate", function() M.select(buf) end,
    { desc = "Mail-Template mit Telescope wählen" })
end

return M
