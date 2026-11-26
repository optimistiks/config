-- Statusline at the bottom + tab bar at the top (only when 2+ tabs)
return {
  "nvim-lualine/lualine.nvim",
  event = "VeryLazy",
  init = function() vim.opt.showmode = false end, -- lualine shows the mode, so hide Vim's "-- INSERT --"
  opts = {
    options = {
      theme = "auto", -- colours follow the current colorscheme (Lumina)
      globalstatus = true, -- one statusline across the bottom, not one per split
      disabled_filetypes = { statusline = { "snacks_dashboard" } },
    },
    sections = {
      lualine_a = { "mode" },
      lualine_b = { -- branch + added/changed/removed counts, both read from gitsigns
        {
          "b:gitsigns_head",
          icon = "",
          fmt = function(s) return #s > 20 and s:sub(1, 19) .. "…" or s end, -- truncate long branch names
        },
        {
          "diff",
          source = function()
            local g = vim.b.gitsigns_status_dict
            if g then return { added = g.added, modified = g.changed, removed = g.removed } end
          end,
        },
      },
      lualine_c = {
        { "filename", path = 4 }, -- parent folder + file: ui/OpportunityTableRow.tsx
        "diagnostics",
      },
      lualine_x = { -- right side: macro recording, plugin updates, active LSP servers, filetype
        { -- "recording @q" while recording a macro
          function() return "recording @" .. vim.fn.reg_recording() end,
          cond = function() return vim.fn.reg_recording() ~= "" end,
        },
        { -- "N updates" when lazy.nvim finds plugin updates
          function() return require("lazy.status").updates() end,
          cond = function() return require("lazy.status").has_updates() end,
        },
        "lsp_status",
        "filetype",
      },
      lualine_y = { "progress" },
      lualine_z = { "location" },
    },
    tabline = { -- one entry per tab, named after its file; mode 2 = number + name
      lualine_a = { { "tabs", mode = 2, path = 0, max_length = function() return vim.o.columns end } },
    },
  },
  config = function(_, opts)
    require("lualine").setup(opts)
    vim.o.showtabline = 1 -- only show the tab bar when there are 2 or more of them
  end,
}
