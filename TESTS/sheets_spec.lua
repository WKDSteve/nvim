-- TESTS/sheets_spec.lua -- the test sheets of TESTS/sheets/*.sheet.lua (testing.sheet), each run by the RPC klicker in
-- a child editor on this config (`config = "user"`; `sheets.user_config = "root"` in .testing.lua: the root of the
-- run, a worktree or the commit `testing ci commit` checks, not the installed config). Busted style on purpose
-- (`.testing.lua` sets the dialect for this file only): each sheet is its own case named `sheet:<id>`, the name
-- `testing sheets report` finds the result by. Not in TESTS/run.lua: the config's own suite stays fast.
--
-- Every case starts the whole config (30-90 s on a busy machine; bindings-check waits up to 120 s for its report on
-- top of that), so this file has limits of its own; every other spec keeps the project's.
-- @timeout case=180000 file=900000
-- The cases run the whole config, which the cache's scanner does not see from this file (it requires only
-- testing.sheet): its code and the sheets are the inputs, so a change to either runs the file again and a commit
-- of docs or other specs keeps the cached verdict. (No plugin/, ftplugin/ or lock file in this config: lazy.nvim's
-- lock file is not tracked.)
-- @cache-inputs init.lua lua/ after/ TESTS/sheets/
---@diagnostic disable: undefined-global

local sheet = require("testing.sheet")
local this = vim.fs.normalize(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p"))
local root = vim.fs.dirname(vim.fs.dirname(this))

describe("test sheets", function()
  for _, path in ipairs(sheet.files(root .. "/TESTS/sheets")) do
    local s, err = sheet.load(path)
    it(s and sheet.spec_name(s) or path, function()
      assert(s, err)
      sheet.check(s, { root = root })
    end)
  end
end)
