-- TESTS/sheets_spec.lua -- the test sheets of TESTS/sheets/*.sheet.lua (testing.sheet), each run by the RPC klicker in
-- a child editor on this config (`config = "user"`; `sheets.user_config = "root"` in .testing.lua: the root of the
-- run, a worktree or the commit `testing ci commit` checks, not the installed config). Busted style on purpose
-- (`.testing.lua` sets the dialect for this file only): each sheet is its own case named `sheet:<id>`, the name
-- `testing sheets report` finds the result by. Not in TESTS/run.lua: the config's own suite stays fast.
--
-- Every case starts the whole config (30-90 s on a busy machine; bindings-check waits up to 120 s for its report on
-- top of that), so this file has limits of its own; every other spec keeps the project's. With more than 30 sheets
-- the whole file took over 15 min on Windows, hence 30 min for the file.
-- @timeout case=180000 file=1800000
-- The cases run the whole config, which the cache's scanner does not see from this file (it requires only
-- testing.sheet): its code and the sheets are the inputs, so a change to either runs the file again and a commit
-- of docs or other specs keeps the cached verdict. (No plugin/, ftplugin/ or lock file in this config: lazy.nvim's
-- lock file is not tracked.)
-- @cache-inputs init.lua lua/ after/ TESTS/sheets/
---@diagnostic disable: undefined-global
-- luacheck: read globals describe it

local sheet = require("testing.sheet")
local this = vim.fs.normalize(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p"))
local root = vim.fs.dirname(vim.fs.dirname(this))
-- The sheets are kept for this config's Windows installation: they drive Windows programs (PowerShell, explorer) and
-- start the plugins installed there. Elsewhere (WSL2, where `testing ci commit --wsl` runs, or a Linux machine) another
-- plugin set is installed (lazy.nvim's lock file is not tracked), so a case there is n/a, not red; on CI a
-- `config = "user"` sheet is a skip anyway. So the WSL2 proof before a push does not check them: the daily smoke
-- alarm (scripts/rauchmelder.ps1, `testing sheets run --all` on the installed config) does, and a change to
-- TESTS/sheets/ or to config code a sheet drives gets one `testing ci commit --no-wsl` before its push.
local on_windows = vim.fn.has("win32") == 1

describe("test sheets", function()
  for _, path in ipairs(sheet.files(root .. "/TESTS/sheets")) do
    local s, err = sheet.load(path)
    it(s and sheet.spec_name(s) or path, function()
      if not on_windows then
        print(
          "n/a  the config's sheets run on its Windows installation (testing ci commit --no-wsl)"
        )
        return
      end
      assert(s, err)
      sheet.check(s, { root = root })
    end)
  end
end)
