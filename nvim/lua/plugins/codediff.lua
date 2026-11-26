-- VS Code-style diff viewer and 3-way merge conflict resolver (:CodeDiff)
return {
  "esmuellert/codediff.nvim",
  cmd = "CodeDiff",
  opts = {
    diff = {
      conflict_result_position = "center", -- theirs | result | ours, side by side
      gutter_signs = true, -- +/- signs: visible in any theme
      highlight_priority = 200, -- diff colours win over LSP/cursorline highlights
      compute_moves = true, -- show moved blocks as moves (gm to align)
      ignore_trim_whitespace = true, -- ignore whitespace-only changes at line start/end
      hide_merge_artifacts = true, -- hide the *.orig / *.BASE.* temp files git leaves during merges
      cycle_hunks_across_files = true, -- next hunk after the last one moves on to the next file
    },
    explorer = { -- the changed-files sidebar
      view_mode = "tree", -- folders as a tree, not a flat list
      line_stats = { enabled = true }, -- +added / -removed line counts per file
    },
    keymaps = {
      view = {
        toggle_explorer = "<leader>E", -- default <leader>b would collide with your <leader>b (buffer) group
      },
    },
  },
  keys = {
    { "<leader>gd", "<cmd>CodeDiff<cr>", desc = "Diff: uncommitted changes" },
    { "<leader>gD", "<cmd>CodeDiff main...<cr>", desc = "Diff: branch vs main" }, -- everything this branch changed, like a PR
    { "<leader>gf", "<cmd>CodeDiff history %<cr>", desc = "File history" },
    {
      "<leader>gm",
      function() vim.cmd("CodeDiff merge " .. vim.fn.fnameescape(vim.fn.expand("%:p"))) end,
      desc = "Resolve conflicts (this file)",
    },
  },
}
