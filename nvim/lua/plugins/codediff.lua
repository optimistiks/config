return {
  "esmuellert/codediff.nvim",
  cmd = "CodeDiff",
  opts = {
    diff = {
      conflict_result_position = "center", -- theirs | result | ours, side by side
      gutter_signs = true, -- +/- signs: visible in any theme
      highlight_priority = 200, -- diff colours win over LSP/cursorline highlights
      compute_moves = true, -- show moved blocks as moves (gm to align)
      ignore_trim_whitespace = true,
      hide_merge_artifacts = true,
      cycle_hunks_across_files = true,
    },
    explorer = {
      view_mode = "tree",
      line_stats = { enabled = true },
    },
    keymaps = {
      view = {
        toggle_explorer = "<leader>E", -- default <leader>b would collide with your <leader>b (buffer) group
      },
    },
  },
  keys = {
    { "<leader>gd", "<cmd>CodeDiff<cr>", desc = "Diff: uncommitted changes" },
    { "<leader>gD", "<cmd>CodeDiff main...<cr>", desc = "Diff: branch vs main" },
    { "<leader>gf", "<cmd>CodeDiff history %<cr>", desc = "File history" },
    {
      "<leader>gm",
      function() vim.cmd("CodeDiff merge " .. vim.fn.fnameescape(vim.fn.expand("%:p"))) end,
      desc = "Resolve conflicts (this file)",
    },
  },
}
