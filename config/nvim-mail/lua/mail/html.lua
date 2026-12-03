local M = {}
local active = {}
local generation = 0

local function root()
  local path = vim.fn.stdpath("cache") .. "/nmail-html"
  vim.fn.mkdir(path, "p", 448)
  return vim.uv.fs_chmod(path, 448) and path or nil
end

local function remove(dir)
  vim.uv.fs_unlink(dir .. "/message.nmailview")
  vim.uv.fs_rmdir(dir)
end

local function clean_stale(path)
  local scan = vim.uv.fs_scandir(path)
  if not scan then return end
  while true do
    local name, kind = vim.uv.fs_scandir_next(scan)
    if not name then break end
    if kind == "directory" and name:match("^message%-[%w]+$") then
      local dir = path .. "/" .. name
      local stat = vim.uv.fs_stat(dir)
      if stat and stat.mtime.sec < os.time() - 24 * 60 * 60 then remove(dir) end
    end
  end
end

local function write_private(path, content)
  local fd = vim.uv.fs_open(path, "w", 384)
  if not fd then return false end
  local written = vim.uv.fs_write(fd, content, 0)
  vim.uv.fs_close(fd)
  return written == #content
end

local function render(raw_message, kind, request)
  local python = vim.g.nmail_python or vim.fn.stdpath("data") .. "/venv/bin/python"
  if vim.fn.executable(python) ~= 1 then
    vim.notify("nmail-Renderer fehlt; Einrichtung in config/mail/README.md.", vim.log.levels.ERROR)
    return
  end
  vim.system({ python, vim.fn.stdpath("config") .. "/python/nmail_workflow.py", "render-viewer", kind or "received" },
      { stdin = raw_message }, function(rendered)
        vim.schedule(function()
          if request ~= generation then return end
          if rendered.code ~= 0 or not rendered.stdout or rendered.stdout == "" then
            vim.notify("HTML-Nachricht konnte nicht sicher dargestellt werden.", vim.log.levels.ERROR)
            return
          end
          if #rendered.stdout > 20 * 1024 * 1024 then
            vim.notify("HTML-Nachricht ist für den MailViewer zu groß.", vim.log.levels.WARN)
            return
          end
          local base = root()
          if not base then
            vim.notify("Privates Vorschau-Verzeichnis fehlt.", vim.log.levels.ERROR)
            return
          end
          clean_stale(base)
          local dir = vim.uv.fs_mkdtemp(base .. "/message-XXXXXX")
          if not dir then return end
          local file = dir .. "/message.nmailview"
          if not write_private(file, rendered.stdout) then
            remove(dir)
            vim.notify("Vorschau konnte nicht gespeichert werden.", vim.log.levels.ERROR)
            return
          end
          active[#active + 1] = dir
          local launcher = vim.g.nmail_viewer_launcher or vim.fn.expand("~/.local/bin/mailviewer")
          vim.system({ launcher, file }, {}, function(result)
            if result.code ~= 0 then
              vim.schedule(function() vim.notify("MailViewer konnte nicht geöffnet werden.", vim.log.levels.ERROR) end)
            end
          end)
        end)
      end)
end

function M.open_raw(raw_message, kind)
  generation = generation + 1
  render(raw_message, kind or "received", generation)
end

function M.open_id(id)
  if not id then
    vim.notify("Bitte eine Nachricht im Thread auswählen.", vim.log.levels.WARN)
    return
  end
  generation = generation + 1
  local request = generation
  vim.system({ "notmuch", "show", "--format=raw", "--entire-thread=false", "id:" .. id }, {}, function(raw)
    if request ~= generation then return end
    if raw.code ~= 0 or not raw.stdout or raw.stdout == "" then
      vim.schedule(function() vim.notify("Nachricht konnte nicht gelesen werden.", vim.log.levels.ERROR) end)
      return
    end
    vim.schedule(function()
      if request == generation then render(raw.stdout, "received", request) end
    end)
  end)
end

function M.open()
  M.open_id(require("notmuch.thread").get_current_message_id())
end

vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    for _, dir in ipairs(active) do remove(dir) end
  end,
})

return M
