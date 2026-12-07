-- Live check: gitsigns follows git run outside the editor by itself. `gitsigns_refresh` (lua/bindings/autocmds/git/)
-- is off by default since gitsigns' own `watch_gitdir` sees an external `git add` and commit; this sheet holds that
-- in the installed config: a file of a fixture repository in a temp folder, changed and written in the editor, then
-- staged and committed by a git process of the sheet. `vim.b.gitsigns_status_dict` follows within 8 s each time,
-- with no FocusGained and no refresh. On CI and without an installed config: a skip.
return {
  id = "nvim-config.gitsigns-external-git",
  title = "nvim-config: gitsigns follows an external git add and commit without gitsigns_refresh",
  task = "nvim-config/sheet-gitsigns-folgt-externem-git-add-und-commit-ohne-config",
  config = "user",
  sizes = { { rows = 30, cols = 120 } },
  steps = {
    { wait = "package.loaded['lazy'] ~= nil", timeout = 10000, note = "the config is up" },
    {
      lua = [[
        vim.opt.shortmess:append("I")
        _G.H = dofile(vim.fn.getcwd() .. "/TESTS/sheets/fixtures/helpers.lua")
        _G.REPO = H.repo(H.tmpdir() .. "/gs", { ["a.txt"] = "one\ntwo\n" })
        _G.GS = function(key)
          local d = vim.b.gitsigns_status_dict
          return type(d) == "table" and (d[key] or 0) or -1
        end
      ]],
      note = "a fixture repository with one committed file",
    },
    {
      expect = [[#vim.tbl_filter(function(a)
        return a.desc == "Git: refresh gitsigns on focus/enter"
      end, vim.api.nvim_get_autocmds({ event = "FocusGained" })) == 0]],
      note = "gitsigns_refresh is off (its default): no refresh on focus",
    },
    { lua = "vim.cmd.edit(vim.fn.fnameescape(REPO .. '/a.txt'))" },
    {
      wait = "type(vim.b.gitsigns_status_dict) == 'table'",
      timeout = 30000,
      note = "gitsigns attached to the file",
    },
    -- case 1: an external `git add`
    { lua = "vim.api.nvim_buf_set_lines(0, 0, 1, false, { 'ONE' }) vim.cmd('silent write')" },
    {
      wait = "GS('changed') == 1",
      timeout = 15000,
      note = "the written change is an unstaged hunk",
    },
    { lua = "H.git(REPO, { 'add', 'a.txt' })", note = "git add from outside the editor" },
    {
      wait = "GS('changed') == 0 and GS('added') == 0 and GS('removed') == 0",
      timeout = 8000,
      note = "after the external git add the hunk is gone within 8 s",
    },
    -- case 2: write in the editor, commit from outside
    { lua = "vim.api.nvim_buf_set_lines(0, -1, -1, false, { 'three' }) vim.cmd('silent write')" },
    { wait = "GS('added') == 1", timeout = 15000, note = "the written line is an unstaged hunk" },
    {
      lua = "H.git(REPO, { 'commit', '-q', '-am', 'external commit' })",
      note = "git commit from outside",
    },
    {
      wait = "GS('changed') == 0 and GS('added') == 0 and GS('removed') == 0",
      timeout = 8000,
      note = "after the external commit the hunk is gone within 8 s",
    },
    {
      expect = "vim.b.gitsigns_status_dict.head == 'main'",
      note = "still on the fixture's branch",
    },
    { expect = "H.no_errors()", note = "no error message on the way" },
  },
}
