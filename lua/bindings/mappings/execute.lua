---@module 'bindings.mappings.execute'
---@brief Keymaps for `:Execute` (`bindings.usrcmds.execute`).
---@description
--- `<leader>ex`  `:Execute`   -- type the text under the cursor / in the selection into the command line
--- `<leader>eX`  `:Execute!`  -- run it at once
---
--- Both work in Normal and Visual mode. In Visual mode the keys type `:Execute` themselves, so the range
--- (`:'<,'>`) is part of the command and the command knows what was selected.
---
--- The keys sit under `<leader>e` (execute) and not on bare `<leader>x`: that one is the start of the
--- Trouble keys (`<leader>xx`, `<leader>xt`, ...) and would wait 'timeoutlen' before it fired.

local M = {}

---@return nil
function M.setup()
  local map = require("lib.nvim.bindings.keymap")

  map(
    "n",
    "<leader>ex",
    "<Cmd>Execute<CR>",
    { desc = "[Execute] Put the `code` / line under the cursor on the command line" }
  )
  map(
    "n",
    "<leader>eX",
    "<Cmd>Execute!<CR>",
    { desc = "[Execute] Run the `code` / line under the cursor" }
  )
  -- Visual: a typed ":" makes the range part of the command line; <Cmd> would leave the marks stale.
  map(
    "x",
    "<leader>ex",
    ":Execute<CR>",
    { desc = "[Execute] Put the selection on the command line" }
  )
  map("x", "<leader>eX", ":Execute!<CR>", { desc = "[Execute] Run the selection" })
end

return M
