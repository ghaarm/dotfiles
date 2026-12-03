-- Anhänge standardmäßig außerhalb des Stow-Links speichern.
vim.keymap.set("n", "s", function()
  local dir = vim.fn.stdpath("data") .. "/attachments"
  vim.fn.mkdir(dir, "p", 448)
  require("notmuch.attach.parts").save_attachment_part(dir, true)
end, { buffer = true, desc = "Anhang privat speichern" })

vim.api.nvim_buf_create_user_command(0, "MailQuickLook", require("mail.quicklook").open,
  { desc = "Ausgewählten Anhang mit Quick Look anzeigen" })
vim.keymap.set("n", "<localleader>q", "<cmd>MailQuickLook<cr>",
  { buffer = true, desc = "Anhang mit Quick Look anzeigen" })
