local M = {}
local state

local function body(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for index, line in ipairs(lines) do
    if line == "" then
      return table.concat(vim.list_slice(lines, index + 1), "\n")
    end
  end
  return ""
end

local function remove(dir)
  vim.uv.fs_unlink(dir .. "/preview.nmailview")
  vim.uv.fs_unlink(dir .. "/next.nmailview")
  vim.uv.fs_rmdir(dir)
end

local function root()
  local path = vim.fn.stdpath("cache") .. "/nmail-live"
  vim.fn.mkdir(path, "p", 448)
  if not vim.uv.fs_chmod(path, 448) then return nil end
  local scan = vim.uv.fs_scandir(path)
  if scan then
    while true do
      local name, kind = vim.uv.fs_scandir_next(scan)
      if not name then break end
      if kind == "directory" and name:match("^preview%-[%w]+$") then
        local dir = path .. "/" .. name
        local stat = vim.uv.fs_stat(dir)
        if stat and stat.mtime.sec < os.time() - 24 * 60 * 60 then remove(dir) end
      end
    end
  end
  return path
end

local function update()
  if not state or not vim.api.nvim_buf_is_valid(state.buf) then return end
  local current = state
  current.generation = current.generation + 1
  local generation = current.generation
  if current.process then current.process:kill(); current.process = nil end
  local python = vim.g.nmail_python or vim.fn.stdpath("data") .. "/venv/bin/python"
  local source = body(current.buf)
  current.process = vim.system({ python, vim.fn.stdpath("config") .. "/python/nmail_workflow.py", "render-markdown" },
    { stdin = source }, function(result)
      vim.schedule(function()
        if state ~= current or generation ~= current.generation then return end
        current.process = nil
        if result.code ~= 0 or not result.stdout then
          vim.notify("Live-Vorschau konnte nicht aktualisiert werden.", vim.log.levels.ERROR)
          return
        end
        local path = current.dir .. "/next.nmailview"
        local document = vim.json.encode({ version = 1, kind = "live", subject = "",
          html = result.stdout, plain = source })
        if #document > 20 * 1024 * 1024 then
          vim.notify("Live-Vorschau ist für den MailViewer zu groß.", vim.log.levels.WARN)
          return
        end
        local fd = vim.uv.fs_open(path, "w", 384)
        if not fd then return end
        local written = vim.uv.fs_write(fd, document, 0)
        vim.uv.fs_close(fd)
        if written ~= #document then vim.uv.fs_unlink(path); return end
        if not vim.uv.fs_rename(path, current.dir .. "/preview.nmailview") then
          vim.uv.fs_unlink(path)
          vim.notify("Live-Vorschau konnte nicht gespeichert werden.", vim.log.levels.ERROR)
          return
        end
        if not current.opened then
          current.opened = true
          local launcher = vim.g.nmail_viewer_launcher or vim.fn.expand("~/.local/bin/mailviewer")
          vim.system({ launcher, "--background", current.dir .. "/preview.nmailview" }, {}, function(open_result)
            if open_result.code ~= 0 then
              vim.schedule(function() vim.notify("Live-Vorschau konnte nicht geöffnet werden.", vim.log.levels.ERROR) end)
            end
          end)
        end
      end)
    end)
end

local function schedule_update()
  if not state then return end
  if state.timer then state.timer:stop(); state.timer:close() end
  local timer = vim.uv.new_timer()
  state.timer = timer
  timer:start(180, 0, vim.schedule_wrap(function()
    if not state or state.timer ~= timer then return end
    timer:stop(); timer:close(); state.timer = nil
    update()
  end))
end

function M.stop()
  if not state then return end
  local old = state
  state = nil
  if old.timer then old.timer:stop(); old.timer:close() end
  if old.process then old.process:kill() end
  pcall(vim.api.nvim_del_augroup_by_id, old.group)
  remove(old.dir)
end

function M.start(buf)
  M.stop()
  local python = vim.g.nmail_python or vim.fn.stdpath("data") .. "/venv/bin/python"
  if vim.fn.executable(python) ~= 1 then
    vim.notify("nmail-Renderer fehlt; Einrichtung in config/mail/README.md.", vim.log.levels.ERROR)
    return
  end
  local base = root()
  if not base then return end
  local dir = vim.uv.fs_mkdtemp(base .. "/preview-XXXXXX")
  if not dir then return end
  local group = vim.api.nvim_create_augroup("NmailLive" .. buf, { clear = true })
  state = { buf = buf, dir = dir, group = group, generation = 0 }
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = group, buffer = buf, callback = schedule_update,
  })
  vim.api.nvim_create_autocmd({ "BufWipeout", "BufDelete" }, {
    group = group, buffer = buf, callback = M.stop,
  })
  update()
end

function M.toggle(buf)
  if state and state.buf == buf then M.stop() else M.start(buf) end
end

function M.setup(buf)
  vim.api.nvim_buf_create_user_command(buf, "MailLivePreview", function() M.start(buf) end, {})
  vim.api.nvim_buf_create_user_command(buf, "MailLivePreviewToggle", function() M.toggle(buf) end, {})
  vim.api.nvim_buf_create_user_command(buf, "MailLivePreviewStop", M.stop, {})
  vim.keymap.set("n", "<localleader>lu", function() M.start(buf) end,
    { buffer = buf, desc = "Live-Markdown-Vorschau starten" })
  for _, lhs in ipairs({ "<localleader>mu", "<localleader>mt" }) do
    vim.keymap.set("n", lhs, function() M.toggle(buf) end,
      { buffer = buf, desc = "Live-Markdown-Vorschau umschalten" })
  end
  vim.keymap.set("n", "<localleader>ms", M.stop,
    { buffer = buf, desc = "Live-Markdown-Vorschau stoppen" })
end

vim.api.nvim_create_autocmd("VimLeavePre", { callback = M.stop })

return M
