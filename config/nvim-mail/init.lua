vim.g.mapleader = " "
vim.g.maplocalleader = ","

require("core")

vim.opt.sessionoptions:remove("buffers")
require("lazy_bootstrap")

-- NVIM_APPNAME trennt Plugin-Daten, Cache, State und Lockfile vom normalen Nvim.
require("lazy").setup({ { import = "plugins" } }, {
  checker = { enabled = false },
  change_detection = { notify = false },
})
