-- Live check: `:Bindings check` runs on the installed config and opens its drift report. The number of findings is in
-- the title (`Bindings — check (N)`). The number depends on what is loaded when the check runs: casedesk.nvim, which
-- the config loads on its own at some point after start, brings about 30 more commands without a cheatsheet row, and
-- autocmds register as the plugins get used. Measured on 2026-12-17 (about 20 runs): 70 to 129 findings. So where the
-- config has casedesk.nvim (the workstation only) the sheet loads it first (one state instead of two), and it allows 170: a number far above that (a past bug reported 218 for
-- one plugin) points at the tool rather than at the bindings. Whether a reported keymap really is missing from the
-- notes tree is a judgement (below).
return {
  id = "nvim-config.bindings-check",
  title = "nvim-config: :Bindings check runs and reports a plausible number of drift findings",
  task = "nvim-config/live-check-structure-jump-and-bindings-check",
  config = "user",
  sizes = { { rows = 30, cols = 120 } },
  steps = {
    {
      lua = "_G.SheetErrors = dofile(vim.fn.getcwd() .. '/TESTS/sheets/fixtures/errors.lua')",
      note = "the no-error check, loaded while the cwd is the project root",
    },
    { wait = "package.loaded['lazy'] ~= nil", timeout = 10000, note = "the config is up" },
    {
      -- a disabled plugin is not in the list, and asking lazy to load it is an error
      lua = [[
        if require('lazy.core.config').plugins['casedesk.nvim'] then
          require('lazy').load({ plugins = { 'casedesk.nvim' } })
        end
      ]],
      note = "casedesk.nvim is loaded before the check: the count must not depend on when the config loads it",
    },
    {
      wait = "(require('lazy.core.config').plugins['casedesk.nvim'] or { _ = { loaded = false } })._.loaded ~= nil",
      timeout = 30000,
      note = "casedesk.nvim is loaded, or this machine does not have it",
    },
    {
      lua = [[
        -- The title of the report float, or nil.
        _G.__report_title = function()
          for _, w in ipairs(vim.api.nvim_list_wins()) do
            local t = vim.api.nvim_win_get_config(w).title
            if type(t) == "table" then
              t = table.concat(vim.tbl_map(function(c) return c[1] end, t))
            end
            if type(t) == "string" and t:find("Bindings", 1, true) and t:find("check", 1, true) then
              return t
            end
          end
        end
      ]],
    },
    -- `input`, not `keys`: the check reads the whole corpus and blocks for many seconds on a cold start.
    { input = ":Bindings check<CR>" },
    { wait = "_G.__report_title() ~= nil", timeout = 120000, note = "the report opens" },
    {
      expect = "tonumber(_G.__report_title():match('%((%d+)%)')) ~= nil",
      note = "the title carries the number of findings",
    },
    {
      expect = "tonumber(_G.__report_title():match('%((%d+)%)')) <= 170",
      note = "at most 170 findings (70 to 129 measured with casedesk.nvim loaded; far more means the tool is suspect)",
    },
    {
      expect = "SheetErrors.none()",
      note = "no error message",
    },
  },
  judge = {
    "Sample against the notes tree: one reported keymap is really missing there, one not reported is really there",
  },
  manual = {
    "Every real finding becomes a task of its own (kind: bug), not text in the test plan",
  },
}
