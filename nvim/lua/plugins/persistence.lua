-- Saves a session per folder on quit; restore it with <leader>qs
return {
  "folke/persistence.nvim",
  event = "BufReadPre",
  opts = {},
  keys = {
    { "<leader>qs", function() require("persistence").load() end, desc = "Restore session (this dir)" },
    { "<leader>ql", function() require("persistence").load({ last = true }) end, desc = "Restore last session" },
    { "<leader>qS", function() require("persistence").select() end, desc = "Pick a session" },
    { "<leader>qd", function() require("persistence").stop() end, desc = "Don't save this session" },
  },
}
