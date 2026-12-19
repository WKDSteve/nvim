-- Live check: the telemetry wiring of the config works as one piece in a real Neovim. The unit specs of both
-- repos check the parts (rescan of `extra` targets, the JSON export with `--only=`, the code state in `info`,
-- `retention_days`, `export.exclude`); this runs them together on the installed config (`config = "user"` of
-- testing.nvim: the real config and its plugins, state and cache in a sandbox, nothing of the person's own data).
-- The export goes into a temp folder of the sandbox. On CI and without an installed config the sheet is a skip.
return {
  id = "nvim-config.telemetry-export",
  title = "nvim-config: :RATelemetry rescan and export-all (Markdown, JSON, code state) work with the real config",
  task = "nvim-config/testblatt-telemetrie-export-der-config-rescan-export-all-mit",
  config = "user",
  sizes = { { rows = 30, cols = 120 } },
  steps = {
    { wait = "package.loaded['lazy'] ~= nil", timeout = 10000, note = "the config is up" },
    {
      wait = "vim.fn.exists(':RATelemetry') == 2",
      timeout = 30000,
      note = ":RATelemetry is there",
    },
    {
      lua = [[
        vim.opt.shortmess:append("I")
        _G.H = dofile(vim.fn.getcwd() .. "/TESTS/sheets/fixtures/helpers.lua")
        _G.TEL = require("runtime-analysis.telemetry")
        _G.OUT = H.tmpdir() .. "/export"
      ]],
      note = "helpers, the telemetry module and a folder for the export",
    },
    {
      lua = "vim.cmd('RATelemetry rescan')",
      note = ":RATelemetry rescan runs without an error",
    },
    {
      expect = "H.heard('function(s) newly wrapped')",
      note = "it reports how many functions it newly wrapped",
    },
    {
      lua = "vim.cmd('RATelemetry export-all ' .. vim.fn.fnameescape(OUT) .. ' --only=nvim-config')",
      timeout = 30000,
      note = "export-all of the config's own namespace into the temp folder",
    },
    {
      lua = [[
        local base = vim.fn.fnamemodify(OUT, ":h")
        -- an existing folder is not overwritten by the default target; with an argument it is the folder itself,
        -- but a `_2` beside it must not hide the files
        local found = vim.fn.glob(base .. "/export*/nvim-config.json", false, true)
        _G.JSON_PATH = found[1]
        _G.MD_PATH = found[1] and (found[1]:gsub("%.json$", ".md")) or nil
      ]],
      note = "locate the two files",
    },
    {
      expect = "JSON_PATH ~= nil and vim.fn.filereadable(JSON_PATH) == 1",
      note = "nvim-config.json was written",
    },
    { expect = "vim.fn.filereadable(MD_PATH) == 1", note = "nvim-config.md was written beside it" },
    {
      lua = [[
        _G.EXPORT = vim.json.decode(table.concat(vim.fn.readfile(JSON_PATH), "\n"))
        local out = vim.fn.system({ "git", "-C", vim.fn.getcwd(), "rev-parse", "HEAD" })
        _G.TREE_COMMIT = vim.v.shell_error == 0 and vim.trim(out) or nil
      ]],
      note = "read the JSON and the commit of the tree under test",
    },
    { expect = "EXPORT.namespace == 'nvim-config'", note = "the JSON names its namespace" },
    {
      expect = "type(EXPORT.host) == 'string' and EXPORT.host ~= ''",
      note = "...and the host it was exported on",
    },
    {
      expect = "TREE_COMMIT == nil or (EXPORT.data.info and EXPORT.data.info.commit == TREE_COMMIT)",
      note = "data.info.commit is the commit of the tree under test",
    },
    { expect = "TEL.retention_days() == 60", note = "retention_days of the config" },
    {
      expect = "vim.tbl_contains(TEL.export_exclude(), 'WKDBook-Tricentis')",
      note = "export.exclude leaves WKDBook-Tricentis out",
    },
  },
}
