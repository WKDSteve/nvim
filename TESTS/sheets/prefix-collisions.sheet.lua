-- Live check: in the installed config no Normal- or Visual-mode key is the start of a longer one (it would wait
-- 'timeoutlen' before it fires), apart from the reasoned exceptions in fixtures/prefix_collisions.lua. Read after
-- VeryLazy with a Lua buffer open, so the keys of the lazy plugins, the Lua filetype and the LSP attach count too.
-- Then the keys moved on 2026-12-07 are typed with 'timeoutlen' at 30 s: a key that still waited would miss the
-- picker's 10 s window. The diagnostics pickers (`<leader>do`/`<leader>wo`) open nothing without a diagnostic, so the
-- sheet sets one of its own first. `<leader>ch` is only a group now: the sheet checks that it has keys under it and
-- no key of its own (which-key opens no popup for keys typed in one piece, so it is not typed).
return {
  id = "nvim-config.prefix-collisions",
  title = "nvim-config: no key is the start of a longer one, and the moved picker keys open at once",
  task = "nvim-config/prefix-kollisionen-der-tasten-detektor-spec-mit",
  config = "user",
  sizes = { { rows = 30, cols = 120 } },
  steps = {
    {
      lua = [[
        _G.SheetErrors = dofile(vim.fn.getcwd() .. "/TESTS/sheets/fixtures/errors.lua")
        _G.Prefix = dofile(vim.fn.getcwd() .. "/TESTS/sheets/fixtures/prefix_collisions.lua")
        -- Whether a picker is open: a window on one of the prompt buffers of the three pickers in this config.
        _G.__picker_open = function()
          local prompts = { TelescopePrompt = true, fzf = true, snacks_picker_input = true }
          for _, w in ipairs(vim.api.nvim_list_wins()) do
            if prompts[vim.bo[vim.api.nvim_win_get_buf(w)].filetype] then
              return true
            end
          end
          return false
        end
        _G.__close_pickers = function()
          for _, w in ipairs(vim.api.nvim_list_wins()) do
            -- Closing one window of a picker closes its siblings too.
            if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_config(w).relative ~= "" then
              pcall(vim.api.nvim_win_close, w, true)
            end
          end
          vim.cmd("stopinsert")
        end
      ]],
      note = "the detector and the no-error check, loaded while the cwd is the project root",
    },
    {
      wait = "package.loaded['which-key'] ~= nil",
      timeout = 15000,
      note = "the config is up (VeryLazy)",
    },
    { lua = [[vim.cmd.edit(vim.fn.getcwd() .. "/lua/machine.lua")]], note = "a Lua buffer" },
    {
      wait = [[#vim.lsp.get_clients({ bufnr = 0 }) > 0]],
      timeout = 30000,
      note = "the Lua server attached, so its buffer-local keys are there",
    },
    {
      expect = "_G.Prefix.none()",
      note = "no key is the start of a longer one (the error names every pair)",
    },
    { lua = "vim.o.timeoutlen = 30000", note = "a key that still waits would now wait 30 s" },
    { keys = " st" },
    { wait = "_G.__picker_open()", timeout = 10000, note = "<leader>st: the tabbed search opens" },
    { lua = "_G.__close_pickers()" },
    { wait = "not _G.__picker_open()", timeout = 5000 },
    { keys = " cH" },
    {
      wait = "_G.__picker_open()",
      timeout = 10000,
      note = "<leader>cH: the colorscheme picker opens",
    },
    { lua = "_G.__close_pickers()" },
    { wait = "not _G.__picker_open()", timeout = 5000 },
    { keys = " dS" },
    { wait = "_G.__picker_open()", timeout = 10000, note = "<leader>dS: document symbols open" },
    { lua = "_G.__close_pickers()" },
    { wait = "not _G.__picker_open()", timeout = 5000 },
    { keys = " wS" },
    { wait = "_G.__picker_open()", timeout = 10000, note = "<leader>wS: workspace symbols open" },
    { lua = "_G.__close_pickers()" },
    { wait = "not _G.__picker_open()", timeout = 5000 },
    {
      lua = [[
        local ns = vim.api.nvim_create_namespace("sheet_prefix_collisions")
        vim.diagnostic.set(ns, 0, {
          { lnum = 0, col = 0, message = "sheet: planted diagnostic", severity = vim.diagnostic.severity.WARN },
        })
      ]],
      note = "a diagnostic of the sheet's own, so the diagnostics pickers have something to list",
    },
    { keys = " do" },
    {
      wait = "_G.__picker_open()",
      timeout = 10000,
      note = "<leader>do: document diagnostics open",
    },
    { lua = "_G.__close_pickers()" },
    { wait = "not _G.__picker_open()", timeout = 5000 },
    { keys = " wo" },
    {
      wait = "_G.__picker_open()",
      timeout = 10000,
      note = "<leader>wo: workspace diagnostics open",
    },
    { lua = "_G.__close_pickers()" },
    { wait = "not _G.__picker_open()", timeout = 5000 },
    {
      expect = [[vim.fn.maparg("<leader>ch", "n") == "" and vim.iter(vim.api.nvim_get_keymap("n")):any(function(m)
        return m.lhs:sub(1, 3) == " ch" and #m.lhs > 3
      end)]],
      note = "<leader>ch: a group of keys, not a key of its own (the colorscheme picker is <leader>cH)",
    },
    { expect = "SheetErrors.none()", note = "no error message" },
  },
}
