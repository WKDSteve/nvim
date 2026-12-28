-- TESTS/repo_groups/repo_groups_spec.lua -- :MyVaults and :MyWeb on throwaway repos; nothing touches the network.
---@diagnostic disable: duplicate-set-field

---@param H table
local function spec(H)
  local eq, ok = H.eq, H.ok
  local groups = require("plugins.personal.core.repo_groups")
  local natives = require("plugins.personal.core.natives")
  local ops = require("bindings.usrcmds.plugin_repos.ops")
  local mod = require("bindings.usrcmds.repo_groups")

  local saved = {
    notify = vim.notify,
    open = vim.ui.open,
    clone = ops.clone_one,
    repos = vim.env.REPOS_DIR,
    rules = vim.env.RULES_VAULT,
    tasks = vim.env.TASKS_VAULT,
    gitcfg = vim.env.GIT_CONFIG_GLOBAL,
    cwd = vim.fn.getcwd(),
  }
  local function restore()
    vim.notify, vim.ui.open, ops.clone_one = saved.notify, saved.open, saved.clone
    vim.env.REPOS_DIR, vim.env.RULES_VAULT, vim.env.TASKS_VAULT =
      saved.repos, saved.rules, saved.tasks
    vim.env.GIT_CONFIG_GLOBAL = saved.gitcfg
    while vim.fn.tabpagenr("$") > 1 do
      vim.cmd("tabclose!")
    end
    vim.fn.chdir(saved.cwd)
  end

  local heard = {}
  vim.notify = function(msg)
    heard[#heard + 1] = msg
  end

  ---Runs one route and returns what it said (it must say something once).
  local function said(routes, path, name)
    heard = {}
    for _, route in ipairs(routes) do
      if route.path[1] == path then
        route.run({ args = { name = name } })
        vim.wait(20000, function()
          return #heard > 0
        end, 10)
        return heard[1] or ""
      end
    end
    error("no route " .. path)
  end

  local passed, err = pcall(function()
    -- the lists
    local seen = {}
    for _, list in ipairs({ groups.vaults, groups.web, natives.list }) do
      for _, entry in ipairs(list) do
        ok(not seen[entry.name], "listed once: " .. entry.name)
        seen[entry.name] = true
        ok(vim.endswith(entry.repo, "/" .. entry.name), "repo matches the name: " .. entry.name)
      end
    end
    for _, route in ipairs(mod.vault_routes()) do
      ok(route.path[1] ~= "pull", "a shared vault checkout is never pulled from here")
    end

    -- the machine check has its own list of the same repos
    local root = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))))
    local script = table.concat(vim.fn.readfile(root .. "/scripts/sync-machine.ps1"), "\n")
    local extra = assert(script:match("%$extra = @(%b())"), "sync-machine.ps1 has $extra")
    for _, entry in ipairs(natives.list) do
      ok(extra:find("'" .. entry.name .. "'", 1, true), "$extra has " .. entry.name)
    end

    -- the folder of a vault
    vim.env.RULES_VAULT, vim.env.TASKS_VAULT = "C:\\elsewhere\\rules", ""
    local by_name = {}
    for _, entry in ipairs(groups.vaults) do
      by_name[entry.name] = entry
    end
    eq(mod.dir_of(by_name["rules-vault"], "/b"), vim.fs.normalize("C:\\elsewhere\\rules"), "env")
    eq(mod.dir_of(by_name["tasks-vault"], "/b"), "/b/tasks-vault", "an empty variable is none")
    eq(mod.dir_of(by_name["telemetry-vault"], "/b"), "/b/telemetry-vault", "no variable")

    -- a fixture: an origin with one commit, cloned as a vault and as a web repo, then one commit further
    vim.env.RULES_VAULT = nil
    local tmp = vim.fs.normalize(H.tmpdir())
    local base = tmp .. "/repos"
    vim.fn.mkdir(base, "p")
    vim.env.REPOS_DIR = base
    -- a git config of its own: the fixture must not depend on the hooks and the signing key of the machine
    vim.fn.writefile({ "[user]", "name = t", "email = t@example.com" }, tmp .. "/gitconfig")
    vim.env.GIT_CONFIG_GLOBAL = tmp .. "/gitconfig"
    local function git(...)
      local res = vim.system({ "git", ... }, { text = true }):wait()
      eq(res.code, 0, table.concat({ ... }, " ") .. ": " .. (res.stderr or ""))
      return vim.trim(res.stdout)
    end
    local origin = tmp .. "/origin"
    local function commit(text)
      vim.fn.writefile({ text }, origin .. "/tasks.html")
      git("-C", origin, "add", "tasks.html")
      git("-C", origin, "commit", "-q", "-m", text)
    end
    git("init", "-q", "-b", "main", origin)
    commit("one")
    git("clone", "-q", origin, base .. "/telemetry-vault")
    git("clone", "-q", origin, base .. "/tasks-web")
    commit("two")

    -- fetch says so, moves nothing; list then shows the distance
    local vault = base .. "/telemetry-vault"
    local head = git("-C", vault, "rev-parse", "HEAD")
    H.has(
      said(mod.vault_routes(), "fetch", "telemetry-vault"),
      "telemetry-vault: new commits fetched",
      "fetch"
    )
    eq(git("-C", vault, "rev-parse", "HEAD"), head, "a fetch leaves the checkout where it was")
    local listed = said(mod.vault_routes(), "list")
    ok(listed:match("telemetry%-vault[^\n]*behind 1"), "list shows the distance: " .. listed)
    ok(listed:match("tricentis%-vault[^\n]*not cloned"), "list names a missing one: " .. listed)

    -- pull: a dirty repo is left alone, a clean one goes forward
    local web = base .. "/tasks-web"
    vim.fn.writefile({ "mine" }, web .. "/note.txt")
    H.has(said(mod.web_routes(), "pull", "tasks-web"), "left alone", "a dirty repo stays")
    vim.fn.delete(web .. "/note.txt")
    vim.fn.writefile({ "# vault" }, vault .. "/README.md")
    H.has(said(mod.web_routes(), "pull", "tasks-web"), "tasks-web: pulled", "a clean one is pulled")
    eq(vim.fn.readfile(web .. "/tasks.html"), { "two" }, "and has the new page")

    -- clone: only what is missing, and the hint about the hook of a hand-pushed vault
    local cloned = {}
    ops.clone_one = function(entry, _, on_done)
      cloned[#cloned + 1] = entry.name
      on_done("cloned")
    end
    local text = said(mod.vault_routes(), "clone")
    ok(not vim.tbl_contains(cloned, "telemetry-vault"), "what is there is not cloned again")
    eq(#cloned, #groups.vaults - 1, "every missing vault is cloned")
    H.has(text, ":MyGit hooks repo tricentis-vault", "the hook is named")

    -- open: the page from disk; a repo without one says so and opens nothing
    local opened = {}
    vim.ui.open = function(target)
      opened[#opened + 1] = target
    end
    for _, route in ipairs(mod.web_routes()) do
      if route.path[1] == "open" then
        route.run({ args = { name = "tasks-web" } })
      end
    end
    eq(opened, { web .. "/tasks.html" }, "open hands the file over")
    H.has(said(mod.web_routes(), "open", "telemetry.web"), "no page", "nothing to open")
    H.has(said(mod.web_routes(), "open", "hub-web"), ":MyWeb clone hub-web", "not cloned")
    eq(#opened, 1, "neither opened anything")

    -- jumpTo: a tab of its own with its own working directory
    local before = vim.fn.getcwd(-1, 1)
    for _, route in ipairs(mod.vault_routes()) do
      if route.path[1] == "jumpTo" then
        route.run({ args = { name = "telemetry-vault" } })
      end
    end
    eq(vim.fn.tabpagenr("$"), 2, "a new tab")
    eq(vim.uv.fs_realpath(vim.fn.getcwd()), vim.uv.fs_realpath(vault), "the tab works in the vault")
    eq(vim.fn.getcwd(-1, 1), before, "the first tab keeps its folder")
    eq(vim.fn.expand("%:t"), "README.md", "on its README")
  end)
  restore()
  if not passed then
    error(err, 0)
  end
end

return spec
