local augroup = vim.api.nvim_create_augroup
local autocmd = vim.api.nvim_create_autocmd

autocmd("TextYankPost", {
  group = augroup("highlight_yank", { clear = true }),
  callback = function()
    vim.hl.on_yank()
  end,
})

autocmd({ "BufWritePre" }, {
  group = augroup("trim_whitespace", { clear = true }),
  pattern = "*",
  callback = function()
    local view = vim.fn.winsaveview()
    vim.cmd([[silent! keeppatterns %s/\s\+$//e]])
    vim.fn.winrestview(view)
  end,
})

autocmd("FileType", {
  group = augroup("close_with_q", { clear = true }),
  pattern = { "help", "qf", "lspinfo", "checkhealth", "man", "diff" },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = event.buf, silent = true })
  end,
})

-- ZenStack's formatter indents by the tab size the editor sends, and schemas
-- are written at 4; at the global 2 it would reindent every line on save.
autocmd("FileType", {
  group = augroup("zmodel_indent", { clear = true }),
  pattern = "zmodel",
  callback = function(event)
    vim.bo[event.buf].shiftwidth = 4
    vim.bo[event.buf].tabstop = 4
    vim.bo[event.buf].softtabstop = 4
  end,
})

local cmdheight_group = augroup("cmdheight_toggle", { clear = true })
autocmd("CmdlineEnter", {
  group = cmdheight_group,
  callback = function()
    vim.o.cmdheight = 1
  end,
})
autocmd("CmdlineLeave", {
  group = cmdheight_group,
  callback = function()
    vim.o.cmdheight = 0
  end,
})

autocmd({ "RecordingEnter", "RecordingLeave" }, {
  group = augroup("lualine_macro_refresh", { clear = true }),
  callback = function()
    pcall(function()
      require("lualine").refresh()
    end)
  end,
})
