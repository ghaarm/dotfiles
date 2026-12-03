local M = {}
local timer
local process
local generation = 0

local function stop_pending()
  generation = generation + 1
  if timer then
    timer:stop()
    timer:close()
    timer = nil
  end
  if process then
    process:kill()
    process = nil
  end
end

local function flatten(nodes, messages)
  for _, node in ipairs(nodes or {}) do
    if type(node) == "table" then
      local msg = node[1]
      if type(msg) == "table" and msg.id then
        messages[#messages + 1] = msg
      end
      flatten(node[2], messages)
    end
  end
end

local function body_parts(parts, plain, html, attachments)
  for _, part in ipairs(parts or {}) do
    if part.filename then
      attachments[#attachments + 1] = part.filename
    elseif type(part.content) == "table" then
      body_parts(part.content, plain, html, attachments)
    elseif type(part.content) == "string" then
      if part["content-type"] == "text/plain" then
        plain[#plain + 1] = part.content
      elseif part["content-type"] == "text/html" then
        html[#html + 1] = part.content
      end
    end
  end
end

local function put(buf, lines)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
end

local function display(buf, result, token)
  if token ~= generation or not vim.api.nvim_buf_is_valid(buf) then return end
  if result.code ~= 0 then
    put(buf, { "Vorschau konnte nicht geladen werden.", vim.trim(result.stderr or "") })
    return
  end
  local ok, json = pcall(vim.json.decode, result.stdout or "")
  if not ok then put(buf, { "Ungültige Notmuch-Antwort." }); return end
  local messages = {}
  for _, thread in ipairs(json or {}) do flatten(thread, messages) end
  table.sort(messages, function(a, b) return (a.timestamp or 0) > (b.timestamp or 0) end)
  local msg = messages[1]
  if not msg then put(buf, { "Keine Nachricht in dieser Ansicht." }); return end
  local h = msg.headers or {}
  local lines = {
    "Subject: " .. (h.Subject or ""), "From: " .. (h.From or ""),
    "To: " .. (h.To or ""), "Date: " .. (h.Date or ""), "",
  }
  local plain, html, attachments = {}, {}, {}
  body_parts(msg.body, plain, html, attachments)
  if #plain > 0 then
    vim.list_extend(lines, vim.split(table.concat(plain, "\n"), "\n", { plain = true }))
  elseif #html > 0 and vim.fn.executable("w3m") == 1 then
    put(buf, vim.list_extend(vim.deepcopy(lines), { "HTML wird als Text geladen …" }))
    process = vim.system({ "w3m", "-T", "text/html", "-dump", "-o", "display_image=0", "-o", "use_cookie=0" },
      { text = true, stdin = table.concat(html, "\n") }, function(rendered)
        vim.schedule(function()
          if token ~= generation then return end
          process = nil
          local next_lines = vim.deepcopy(lines)
          vim.list_extend(next_lines, vim.split(rendered.code == 0 and rendered.stdout or "HTML konnte nicht gerendert werden.", "\n", { plain = true }))
          if #attachments > 0 then
            next_lines[#next_lines + 1] = ""
            next_lines[#next_lines + 1] = "Attachments: " .. table.concat(attachments, ", ")
          end
          put(buf, next_lines)
        end)
      end)
    return
  else
    lines[#lines + 1] = "[Kein darstellbarer Textteil]"
  end
  if #attachments > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Attachments: " .. table.concat(attachments, ", ")
  end
  put(buf, lines)
end

function M.update(buf, thread_id, query)
  stop_pending()
  if not thread_id then put(buf, { "Keine Nachricht ausgewählt." }); return end
  local token = generation
  local pending = vim.uv.new_timer()
  timer = pending
  pending:start(vim.g.nmail_preview_debounce_ms or 150, 0, vim.schedule_wrap(function()
    if timer ~= pending then return end
    pending:stop(); pending:close(); timer = nil
    if token ~= generation then return end
    -- --entire-thread=false beschränkt den Inhalt auf den gewählten Ordner.
    process = vim.system({ "notmuch", "show", "--format=json", "--entire-thread=false",
      "--exclude=false", "--include-html", "--decrypt=false",
      "thread:" .. thread_id .. " and (" .. query .. ")" }, { text = true }, function(result)
      vim.schedule(function()
        if token ~= generation then return end
        process = nil
        display(buf, result, token)
      end)
    end)
  end))
end

function M.stop() stop_pending() end
return M
