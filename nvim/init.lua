-- Make sure to setup `mapleader` and `maplocalleader` before
-- loading lazy.nvim so that mappings are correct.
-- This is also a good place to setup other settings (vim.opt)
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
-- turn off language providers (only old remote plugins need them); keeps :checkhealth clean
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_perl_provider = 0

-- OPTIONS
vim.opt.clipboard = "unnamedplus" -- y/p use the system clipboard
vim.opt.ignorecase = true -- search ignores case...
vim.opt.smartcase = true -- ...unless you type a capital letter
vim.opt.number = true -- line numbers
vim.opt.relativenumber = true -- relative numbers, for jumps like 5j
vim.opt.statuscolumn = [[%!v:lua.require'snacks.statuscolumn'.get()]] -- Snacks draws the gutter (numbers + git signs)
vim.opt.autoread = true -- reload files changed outside Neovim (if you have no unsaved edits)
vim.opt.undofile = true -- keep undo history after closing a file (the big one)
vim.opt.scrolloff = 8 -- keep 8 lines visible above/below the cursor
vim.opt.splitright = true -- vertical splits open on the right
vim.opt.splitbelow = true -- horizontal splits open below
vim.opt.cursorline = true -- highlight the current line
vim.opt.inccommand = "split" -- live preview of :s/old/new/ replacements, in a split
require("vim._core.ui2").enable({ msg = { target = "msg" } }) -- experimental 0.12 message UI: no "Press ENTER" interruptions
-- vim.opt.updatetime = 200
-- vim.opt.timeoutlen = 300

-- turn off s (substitute char) so Vim doesn't wait on it and mini.surround can use s as its prefix
vim.keymap.set({ "n", "x" }, "s", "<Nop>")

-- COPY FILE PATHS (<leader>y group)

-- copy the file path relative to the project (src/ui/Button.tsx)
vim.keymap.set("n", "<leader>yr", function()
  local path = vim.fn.expand("%:.")
  vim.fn.setreg("+", path)
  vim.notify("Copied: " .. path)
end, { desc = "Copy relative path" })

-- In visual mode: copy relative path with the selected line range (file.tsx:50-54)
vim.keymap.set("x", "<leader>yr", function()
  local a, b = vim.fn.line("v"), vim.fn.line(".")
  if a > b then a, b = b, a end -- works whichever direction you selected in
  local ref = vim.fn.expand("%:.") .. ":" .. a .. (a ~= b and ("-" .. b) or "")
  vim.fn.setreg("+", ref)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
  vim.notify("Copied: " .. ref)
end, { desc = "Copy path with line range" })

-- copy the full absolute path (/Users/.../Button.tsx)
vim.keymap.set("n", "<leader>ya", function()
  local path = vim.fn.expand("%:p")
  vim.fn.setreg("+", path)
  vim.notify("Copied: " .. path)
end, { desc = "Copy absolute path" })

-- copy just the file name (Button.tsx)
vim.keymap.set("n", "<leader>yf", function()
  local name = vim.fn.expand("%:t")
  vim.fn.setreg("+", name)
  vim.notify("Copied: " .. name)
end, { desc = "Copy file name" })

-- reload files edited elsewhere (Cursor, lazygit) when you come back to Neovim; works with autoread
vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
  desc = "Check for files changed outside Neovim",
  callback = function()
    if vim.o.buftype ~= "nofile" then vim.cmd("checktime") end
  end,
})

-- (disabled) vscode-neovim redraw workaround, kept for reference
--[[
-- https://github.com/vscode-neovim/vscode-neovim/issues/2117
if vim.g.vscode then
  -- Workaround for vscode-neovim UI desync (issue #2117)

  -- 1. Redraw on CursorHold (idle for some time)
  local redraw_fix = vim.api.nvim_create_augroup('VSCodeRedrawFix', { clear = true })
  vim.api.nvim_create_autocmd('CursorHold', {
    group = redraw_fix,
    callback = function()
      vim.cmd('silent! mode')  -- triggers a lightweight redraw
    end,
  })

  -- 2. Redraw immediately after text changes (e.g., visual delete)
  local redraw_group = vim.api.nvim_create_augroup('RedrawOnDelete', { clear = true })
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = redraw_group,
    callback = function()
      if vim.fn.mode() == 'n' then
        vim.cmd('silent! mode')  -- refresh UI after delete/insert
      end
    end,
  })
end
]]

-- PLUGIN MANAGER

-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

-- require("config.options")

-- Setup lazy.nvim
require("lazy").setup({
  spec = {
    { import = "plugins" }, -- loads every file in lua/plugins/
  },
  -- Configure any other settings here. See the documentation for more details.
  -- colorscheme that will be used when installing plugins.
  install = { colorscheme = { "lumina-vitrail-dark" } },
  -- automatically check for plugin updates
  checker = { enabled = true },
})

-- require("config.keymaps")

-- :w always creates any missing folders
vim.api.nvim_create_autocmd("BufWritePre", {
  desc = "Create missing parent directories on save",
  callback = function(ev)
    if ev.match:match("^%w%w+:[\\/][\\/]") then return end -- skip URLs like oil://
    local file = vim.uv.fs_realpath(ev.match) or ev.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})
