local M = {}

function M.copy_current_dir()
  local dir

  if vim.bo.filetype == "oil" then
    dir = require("oil").get_current_dir()
  elseif vim.api.nvim_buf_get_name(0) ~= "" then
    dir = vim.fn.expand("%:p:h")
  else
    dir = vim.fn.getcwd()
  end

  if not dir or dir == "" then
    vim.notify("Kein Verzeichnis gefunden", vim.log.levels.WARN)
    return
  end

  vim.fn.setreg("+", dir)
  vim.notify("Pfad kopiert: " .. dir)
end

vim.api.nvim_create_user_command("Cwd", M.copy_current_dir, {
  desc = "Aktuellen Verzeichnispfad anzeigen und kopieren",
})

return M
