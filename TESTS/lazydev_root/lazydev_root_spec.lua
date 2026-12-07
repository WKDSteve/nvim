-- TESTS/lazydev_root/lazydev_root_spec.lua -- lazydev.nvim's worktree lookup is answered without git.
--
-- lazydev.nvim's `resolve_root()` ran `git rev-parse` twice through vim.fn.systemlist (synchronous) whenever the
-- cwd is a linked worktree (testing perf 2026-11-20, sheet nvim-config.no-sync-spawn-on-open). config.lazydev_root
-- fills lazydev's cache entry first. The seeding part runs with every process start forbidden. With lazydev
-- installed, its real `resolve_root()` runs once on its own (git) and once on the seeded cache with a
-- vim.fn.systemlist that throws: `rewrite()` must give the same paths both ways, for a worktree and a plain checkout.
---@diagnostic disable: duplicate-set-field

---@param H table
return function(H)
  local eq, ok = H.eq, H.ok
  local lr = require("config.lazydev_root")

  local saved = { systemlist = vim.fn.systemlist, system = vim.system, fn_system = vim.fn.system }
  local function forbid()
    local function boom(cmd)
      error(
        "process started: " .. (type(cmd) == "table" and table.concat(cmd, " ") or tostring(cmd))
      )
    end
    vim.fn.systemlist, vim.fn.system, vim.system = boom, boom, boom
  end
  local function restore()
    vim.fn.systemlist, vim.fn.system, vim.system = saved.systemlist, saved.fn_system, saved.system
  end

  local base = H.tmpdir()
  local cwd = vim.uv.cwd()

  -- seed(): lazydev's own key, only into an empty entry of a loaded lazydev.pkg, no process
  local real_pkg = package.loaded["lazydev.pkg"]
  forbid()
  local passed, err = pcall(function()
    local fake = { resolved = {} }
    package.loaded["lazydev.pkg"] = fake
    ok(lr.seed(base .. "/"), "seeds an empty entry")
    eq(fake.resolved[vim.fs.normalize(base .. "/")], false, "under lazydev's key, as `false`")
    fake.resolved[lr.key(base)] = { root = "x", target = "y" }
    ok(not lr.seed(base), "never overwrites what lazydev set")
    eq(fake.resolved[lr.key(base)], { root = "x", target = "y" }, "the entry stays lazydev's")
    package.loaded["lazydev.pkg"] = {}
    ok(not lr.seed(base), "a lazydev without `resolved`: nothing, the old behaviour")
    package.loaded["lazydev.pkg"] = nil
    ok(not lr.seed(base), "lazydev not loaded: nothing")

    -- DirChanged fills the new cwd's entry, still without a process
    package.loaded["lazydev.pkg"] = fake
    fake.resolved = {}
    lr.setup()
    vim.cmd.cd(vim.fn.fnameescape(base))
    vim.cmd.cd(vim.fn.fnameescape(cwd))
    eq(fake.resolved[lr.key(base)], false, "DirChanged filled the entry")
  end)
  restore()
  pcall(vim.api.nvim_del_augroup_by_name, "config_lazydev_root")
  package.loaded["lazydev.pkg"] = real_pkg
  vim.cmd.cd(vim.fn.fnameescape(cwd))
  if not passed then
    error(err, 0)
  end

  -- setup() before lazydev loads: the first `require("lazydev.pkg")` comes back already seeded (a stand-in module
  -- on the runtimepath; `User LazyLoad` was too late in the real config, lazydev had asked git by then). A searcher
  -- sits in front of preload here and finds the module, the way lazy.nvim's loader does in testing.nvim's child
  -- editor (a preload hook was passed over there).
  local fake_rt = base .. "/fake_rt"
  vim.fn.mkdir(fake_rt .. "/lua/lazydev", "p")
  H.write(fake_rt .. "/lua/lazydev/pkg.lua", "return { resolved = {} }\n")
  local function front(name)
    if name == "lazydev.pkg" then
      return loadfile(fake_rt .. "/lua/lazydev/pkg.lua")
    end
    return nil
  end
  table.insert(package.loaders, 1, front)
  package.loaded["lazydev.pkg"] = nil
  forbid()
  local pre_ok, pre_err = pcall(function()
    lr.setup()
    local hook = lr._searcher
    ok(
      hook ~= nil and package.loaders[1] == hook,
      "setup() waits for lazydev.pkg in front of the searchers"
    )
    local mod = require("lazydev.pkg")
    eq(mod.resolved[lr.key(cwd)], false, "the first require comes back seeded")
    eq(lr._searcher, nil, "the hook is one-shot")
    ok(not vim.tbl_contains(package.loaders, hook), "and gone from package.loaders")
    eq(require("lazydev.pkg"), mod, "require keeps the real module")
  end)
  restore()
  pcall(vim.api.nvim_del_augroup_by_name, "config_lazydev_root")
  package.loaded["lazydev.pkg"] = real_pkg
  for i = #package.loaders, 1, -1 do
    if package.loaders[i] == front then
      table.remove(package.loaders, i)
    end
  end
  if not pre_ok then
    error(pre_err, 0)
  end

  -- the real lazydev.nvim against a real worktree, when both are there
  local dir = vim.fn.stdpath("data") .. "/lazy/lazydev.nvim"
  if vim.fn.isdirectory(dir) ~= 1 or vim.fn.executable("git") ~= 1 then
    print(
      "n/a  lazydev.nvim or git missing here: the comparison with the real resolve_root() is skipped"
    )
    return
  end
  local function git(d, ...)
    local res = vim.system({ "git", "-C", d, ... }, { text = true }):wait()
    assert(res.code == 0, table.concat({ ... }, " ") .. ": " .. tostring(res.stderr))
  end
  local main = base .. "/main"
  vim.fn.mkdir(main .. "/lua", "p")
  git(main, "init", "-q")
  H.write(main .. "/lua/a.lua", "return 1\n")
  git(main, "add", "lua/a.lua")
  git(
    main,
    "-c",
    "user.name=t",
    "-c",
    "user.email=t@t",
    "-c",
    "commit.gpgsign=false",
    "commit",
    "-q",
    "-m",
    "a"
  )
  local wt = base .. "/wt"
  git(main, "worktree", "add", "-q", "--detach", wt)

  vim.opt.rtp:prepend(dir)
  package.loaded["lazydev.pkg"] = nil
  local pkg
  local ran, err2 = pcall(function()
    -- the way the config does it: setup() first, then lazydev loads in the worktree
    vim.cmd.cd(vim.fn.fnameescape(wt))
    lr.setup()
    pkg = require("lazydev.pkg")
    eq(pkg.resolved[lr.key(wt)], false, "the real lazydev.pkg comes back seeded")
    forbid()
    local first = pkg.resolve_root()
    restore()
    eq(first, false, "its first resolve_root() starts no git")
    pcall(vim.api.nvim_del_augroup_by_name, "config_lazydev_root")
    ok(
      type(pkg.resolved) == "table" and type(pkg.resolve_root) == "function",
      "lazydev still has the cache"
    )
    -- paths lazydev rewrites: below the main checkout, below the worktree, elsewhere
    local probes = { main .. "/lua/a.lua", wt .. "/lua/a.lua", base .. "/elsewhere/x.lua" }
    for _, where in ipairs({ wt, main }) do
      vim.cmd.cd(vim.fn.fnameescape(where))
      pkg.resolved = {}
      local own = pkg.resolve_root() -- lazydev's own answer, with git
      local own_paths = vim.tbl_map(pkg.rewrite, probes)
      if type(own) == "table" then
        ok(
          vim.fn.isdirectory(own.target) == 0,
          where
            .. ": lazydev's target is no folder (git's error text): "
            .. own.target
            .. " -- if lazydev maps worktrees now, config.lazydev_root must store the real target"
        )
      end
      pkg.resolved = {}
      ok(lr.seed(), where .. ": seeded")
      forbid()
      local seeded = pkg.resolve_root()
      local seeded_paths = vim.tbl_map(pkg.rewrite, probes)
      restore()
      eq(seeded, false, where .. ": resolve_root() answers from the cache, no git")
      eq(seeded_paths, own_paths, where .. ": rewrite() gives the same paths as lazydev on its own")
    end
  end)
  restore()
  vim.cmd.cd(vim.fn.fnameescape(cwd))
  package.loaded["lazydev.pkg"] = nil
  vim.opt.rtp:remove(dir)
  if not ran then
    error(err2, 0)
  end
end
