-- Plattformabhängige Einstellungen für dieselbe Neovim-Konfiguration.
-- Optionale lokale Overrides (absolute Pfade oder ~): NVIM_BIBFILE, NVIM_PYTHON3_HOST.
local M = {}

M.is_mac = vim.fn.has("mac") == 1
M.is_linux = vim.fn.has("linux") == 1
-- Nix-Darwin bleibt bei der bisherigen macOS-Konfiguration.
M.is_nixos = M.is_linux and vim.fn.isdirectory("/run/current-system/sw/bin") == 1

local home = vim.uv.os_homedir()

local function path_from_env(name, fallback)
  local value = vim.env[name]
  if value and value ~= "" then
    return vim.fn.expand(value)
  end
  return fallback
end

M.bibfile = path_from_env(
  "NVIM_BIBFILE",
  home .. (M.is_mac and "/Library/texmf/bibtex/bib/Zotero.bib" or "/texmf/bibtex/bib/Zotero.bib")
)

-- Bestehenden Python-Provider am Mac beibehalten; Linux darf den
-- systemseitigen Provider verwenden, wenn kein eigenes venv vorhanden ist.
local python = path_from_env("NVIM_PYTHON3_HOST", home .. "/neovim-venv/bin/python3")
if M.is_mac or vim.fn.executable(python) == 1 then
  M.python3_host = python
end

M.opener = M.is_mac and "open" or "xdg-open"
M.browser_args = M.is_mac and { "--background" } or {}
M.typst_preview_open_cmd = M.is_mac and [[open -a "Orion" "%s"]] or [[xdg-open "%s"]]

return M
