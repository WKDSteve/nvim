-- Feature sheet: `:MyVaults list`, `:MyVaults jumpTo <name>` and `:MyWeb open <name>` (lua/bindings/usrcmds/repo_groups/),
-- typed in the installed config, on a fixture: the child's $REPOS_DIR is a temp folder with a git repo `telemetry-vault`
-- and one `tasks-web` with a page. git runs for real on the fixture; the browser does not (`vim.ui.open` is a
-- recorder). Never the real repos: the sheet stops before the first command when $REPOS_DIR is not the fixture.
return {
  id = "nvim-config.repo-groups",
  feature = "nvim-config.repo-groups",
  title = "nvim-config: :MyVaults list and jumpTo, :MyWeb open on fixture checkouts",
  task = "nvim-config/my-usercmds-durchchecken-aktualisieren-und-neue-vorschlagen",
  config = "user",
  sizes = { { rows = 30, cols = 120 } },
  steps = {
    { wait = "package.loaded['lazy'] ~= nil", timeout = 10000, note = "the config is up" },
    { wait = "vim.fn.exists(':MyVaults') == 2", timeout = 30000, note = ":MyVaults is there" },
    {
      lua = [[
        vim.opt.shortmess:append("I")
        _G.H = dofile(vim.fn.getcwd() .. "/TESTS/sheets/fixtures/helpers.lua")
        H.runtime("stand_ins", vim.env.TESTING_FAKES, {})
        _G.BASE = H.tmpdir() .. "/repos"
        _G.VAULT = H.repo(BASE .. "/telemetry-vault", { ["README.md"] = "# fixture\n" })
        _G.WEB = H.repo(BASE .. "/tasks-web", { ["tasks.html"] = "<p>fixture</p>\n" })
        vim.env.REPOS_DIR, vim.env.RULES_VAULT, vim.env.TASKS_VAULT = BASE, nil, nil
        _G.OPENED = {}
        vim.ui.open = function(target) OPENED[#OPENED + 1] = vim.fs.normalize(target) end
      ]],
      note = "$REPOS_DIR is a temp folder with two fixture checkouts, the browser is a recorder",
    },
    {
      expect = "vim.fs.normalize(vim.env.REPOS_DIR) == BASE",
      note = "only the fixture is touched",
    },
    { keys = ":MyVaults list<CR>" },
    {
      wait = "H.heard('telemetry-vault') and H.heard('not cloned')",
      timeout = 20000,
      note = "the list has the state of the vault that is there and names the missing ones",
    },
    { keys = ":MyWeb open tasks-web<CR>" },
    {
      wait = "OPENED[1] == vim.fs.normalize(WEB .. '/tasks.html')",
      timeout = 5000,
      note = "the page is handed over from disk",
    },
    { lua = [[ vim.cmd.edit(WEB .. "/tasks.html") ]], note = "a file of another repo is open" },
    -- a markdown file opens with a `silent!` unmap that still sets v:errmsg (E31)
    { keys = ":MyVaults jumpTo telemetry-vault<CR>", ignore_errmsg = true },
    {
      wait = "vim.fn.tabpagenr('$') == 2 and vim.uv.fs_realpath(vim.fn.getcwd()) == vim.uv.fs_realpath(VAULT)",
      timeout = 10000,
      note = "a new tab that works in the vault",
    },
    {
      expect = "vim.fs.normalize(vim.fn.expand('%:p')):sub(-26) == '/telemetry-vault/README.md'",
      note = "on the README of the vault",
    },
    { expect = "H.no_errors()", note = "no error message on the way" },
  },
  judge = {
    "The list says per vault in one line what is there, how it stands and where it lies",
  },
}
