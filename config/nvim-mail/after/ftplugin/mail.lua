if vim.fs.basename(vim.api.nvim_buf_get_name(0)):match("^thread:") then
  vim.keymap.set("n", "r", function() require("mail.reply").open("sender") end,
    { buffer = true, desc = "Nur dem Absender antworten" })
  vim.keymap.set("n", "R", function() require("mail.reply").open("all") end,
    { buffer = true, desc = "Allen antworten" })
  vim.keymap.set("n", "O", require("mail.html").open,
    { buffer = true, desc = "Nachricht sicher im Browser öffnen" })
  vim.keymap.set("n", "f", function() require("mail.forward").open(false) end,
    { buffer = true, desc = "Nachricht inline weiterleiten" })
  vim.keymap.set("n", "F", function() require("mail.forward").open(true) end,
    { buffer = true, desc = "Originalnachricht als .eml weiterleiten" })
end
vim.opt_local.wrap = true
vim.opt_local.linebreak = true
vim.opt_local.spell = true
vim.opt_local.spelllang = { "de", "en" }
vim.opt_local.textwidth = 0
vim.opt_local.formatoptions:remove({ "t", "c", "r", "o" })
vim.opt_local.undofile = true
vim.opt_local.swapfile = false
vim.opt_local.backup = false
vim.opt_local.writebackup = false
require("mail.compose").setup(vim.api.nvim_get_current_buf())
