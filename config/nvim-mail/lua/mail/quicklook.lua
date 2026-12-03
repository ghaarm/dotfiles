local M = {}
local extractor = require("notmuch.attach.incoming.extractor")

local extensions = {
  ["application/pdf"] = "pdf",
  ["image/png"] = "png",
  ["image/jpeg"] = "jpg",
  ["image/gif"] = "gif",
  ["image/webp"] = "webp",
  ["image/heic"] = "heic",
  ["text/plain"] = "txt",
}

local function remove_private_dir(dir)
  if not dir then return end
  local handle = vim.uv.fs_scandir(dir)
  if handle then
    while true do
      local name, kind = vim.uv.fs_scandir_next(handle)
      if not name then break end
      if kind == "file" and name:match("^preview%.[%w]+$") then
        vim.uv.fs_unlink(dir .. "/" .. name)
      end
    end
  end
  vim.uv.fs_rmdir(dir)
end

local function private_root()
  local root = vim.fn.stdpath("cache") .. "/nmail-quicklook"
  vim.fn.mkdir(root, "p", 448)
  local ok = vim.uv.fs_chmod(root, 448)
  return ok and root or nil
end

local function clean_stale(root)
  local handle = vim.uv.fs_scandir(root)
  if not handle then return end
  local cutoff = os.time() - 30 * 24 * 60 * 60
  while true do
    local name, kind = vim.uv.fs_scandir_next(handle)
    if not name then break end
    if kind == "directory" and name:match("^preview%-[%w]+$") then
      local path = root .. "/" .. name
      local stat = vim.uv.fs_stat(path)
      if stat and stat.mtime and stat.mtime.sec < cutoff then remove_private_dir(path) end
    end
  end
end

function M.open()
  if vim.bo.filetype ~= "notmuch-attach" then return end
  local id = vim.api.nvim_buf_get_name(0):match("id:(.+)$")
  local parts = vim.b.mime_parts_list
  local row = vim.api.nvim_win_get_cursor(0)[1] - 3
  local part = type(parts) == "table" and parts[row]
  if not id or not part then
    vim.notify("Bitte einen Anhang auswählen.", vim.log.levels.WARN)
    return
  end
  local extension = extensions[part.content_type or ""]
  if not extension then
    vim.notify("Quick Look unterstützt diesen MIME-Typ hier nicht.", vim.log.levels.WARN)
    return
  end
  local root = private_root()
  if not root then
    vim.notify("Privates Quick-Look-Verzeichnis konnte nicht angelegt werden.", vim.log.levels.ERROR)
    return
  end
  clean_stale(root)
  local dir = vim.uv.fs_mkdtemp(root .. "/preview-XXXXXX")
  if not dir then
    vim.notify("Privates Quick-Look-Verzeichnis konnte nicht angelegt werden.", vim.log.levels.ERROR)
    return
  end
  local path = dir .. "/preview." .. extension
  local extracted, err = extractor.extract_to_path(id, part.id, path)
  if not extracted then
    remove_private_dir(dir)
    vim.notify(err or "Anhang konnte nicht extrahiert werden.", vim.log.levels.ERROR)
    return
  end
  local stat = vim.uv.fs_stat(path)
  if not stat or stat.size == 0 then
    remove_private_dir(dir)
    vim.notify("Anhang ist leer oder nicht mehr vorhanden.", vim.log.levels.WARN)
    return
  end
  local ok = pcall(vim.system, { "/usr/bin/qlmanage", "-p", path }, { text = true }, function(result)
    vim.schedule(function()
      remove_private_dir(dir)
      if result.code ~= 0 then
        vim.notify("Quick Look konnte den Anhang nicht anzeigen.", vim.log.levels.WARN)
      end
    end)
  end)
  if not ok then
    remove_private_dir(dir)
    vim.notify("Quick Look konnte nicht gestartet werden.", vim.log.levels.ERROR)
  end
end

return M
