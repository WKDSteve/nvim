-- TESTS/git_hooks/git_hooks_spec.lua -- :MyGit hooks: hook state, install plan and a real install.sh run.

---@param H table
return function(H)
  local eq, ok = H.eq, H.ok
  local hooks = require("bindings.usrcmds.git_hooks")

  -- classify: marker present = ours, other content = foreign, no file = missing
  eq(hooks.classify(nil, "# large-files-hook"), "missing", "no file is missing")
  eq(
    hooks.classify("#!/bin/sh\n# large-files-hook\n", "# large-files-hook"),
    "ok",
    "marker means ours"
  )
  eq(
    hooks.classify("#!/bin/sh\necho hi\n", "# large-files-hook"),
    "foreign",
    "other content is foreign"
  )

  -- the manual-push repos expect pre-push as well, the others do not
  local function names(list)
    return vim.tbl_map(function(h)
      return h.name
    end, list)
  end
  eq(names(hooks.expected("lib.nvim")), { "pre-commit", "commit-msg" }, "plain repo")
  eq(
    names(hooks.expected("tricentis-vault")),
    { "pre-commit", "commit-msg", "pre-push" },
    "manual-push repo"
  )

  -- repo_state summary
  local function files(map)
    return function(hook)
      return map[hook]
    end
  end
  eq(hooks.repo_state("lib.nvim", files({})), "missing", "nothing installed")
  eq(
    hooks.repo_state("lib.nvim", files({ ["pre-commit"] = "# large-files-hook" })),
    "partial",
    "one of two"
  )
  eq(
    hooks.repo_state(
      "lib.nvim",
      files({ ["pre-commit"] = "# large-files-hook", ["commit-msg"] = "# no-claude-trailer-hook" })
    ),
    "ok",
    "both installed"
  )
  eq(
    hooks.repo_state("lib.nvim", files({ ["pre-commit"] = "echo mine" })),
    "foreign",
    "a foreign hook wins over the rest"
  )

  -- plan: manual-push repos get a second call with --manual-push-only
  local calls = hooks.plan_calls("bash", "install.sh", "B", { "lib.nvim", "tricentis-vault" })
  eq(#calls, 2, "two install.sh calls")
  eq(calls[1], { "bash", "install.sh", "B/lib.nvim", "B/tricentis-vault" }, "default call")
  eq(
    calls[2],
    { "bash", "install.sh", "--manual-push-only", "B/tricentis-vault" },
    "manual-push call"
  )
  eq(
    #hooks.plan_calls("bash", "install.sh", "B", { "lib.nvim" }),
    1,
    "no second call without a manual repo"
  )

  -- plan with a choice of hooks
  local function plan(list, kinds)
    return hooks.plan_calls("bash", "install.sh", "B", list, kinds)
  end
  eq(
    plan({ "lib.nvim" }, { "pre-commit" }),
    { { "bash", "install.sh", "--pre-commit-only", "B/lib.nvim" } },
    "pre-commit only"
  )
  eq(
    plan({ "lib.nvim" }, { "commit-msg" }),
    { { "bash", "install.sh", "--commit-msg-only", "B/lib.nvim" } },
    "commit-msg only"
  )
  eq(
    plan({ "lib.nvim" }, { "pre-commit", "commit-msg" }),
    { { "bash", "install.sh", "B/lib.nvim" } },
    "both = the default call"
  )
  eq(
    plan({ "lib.nvim", "tricentis-vault" }, { "pre-push" }),
    { { "bash", "install.sh", "--manual-push-only", "B/tricentis-vault" } },
    "pre-push reaches only the manual-push repo"
  )
  eq(plan({ "lib.nvim" }, { "pre-push" }), {}, "pre-push for a plain repo is nothing")

  -- repos(): only folders with a .git
  local base = H.tmpdir()
  vim.fn.mkdir(base .. "/with-git/.git", "p")
  vim.fn.mkdir(base .. "/plain", "p")
  eq(hooks.repos(base), { "with-git" }, "repos lists git folders only")

  -- hooks_dir(): the hooks folder of a worktree or submodule comes from its `.git` file, never from a git process.
  -- `vim.system` is a stand-in whose `wait()` throws: the old code waited on `git rev-parse --git-common-dir` (57 ms
  -- freeze per repo, testing perf 2026-11-21).
  do
    local saved_system = vim.system
    local started = {}
    vim.system = function(argv)
      started[#started + 1] = table.concat(argv, " ")
      return {
        wait = function()
          error("waited for " .. table.concat(argv, " "))
        end,
      }
    end
    local done_ok, err = pcall(function()
      local main = base .. "/main"
      vim.fn.mkdir(main .. "/.git/worktrees/wt", "p")
      H.write(main .. "/.git/worktrees/wt/commondir", "../..\n")
      -- a linked worktree, relative gitdir like `git worktree add --relative-paths` writes it
      vim.fn.mkdir(base .. "/wt", "p")
      H.write(base .. "/wt/.git", "gitdir: ../main/.git/worktrees/wt\n")
      -- a submodule: absolute gitdir, no commondir (its git dir is the common one)
      vim.fn.mkdir(main .. "/.git/modules/sub", "p")
      vim.fn.mkdir(base .. "/sub", "p")
      H.write(base .. "/sub/.git", "gitdir: " .. main .. "/.git/modules/sub\n")
      -- a broken `.git` file
      vim.fn.mkdir(base .. "/broken", "p")
      H.write(base .. "/broken/.git", "not a git pointer\n")

      eq(hooks._hooks_dir(main), main .. "/.git/hooks", "a plain repo keeps .git/hooks")
      eq(
        vim.fs.normalize(hooks._hooks_dir(base .. "/wt")),
        vim.fs.normalize(main .. "/.git/hooks"),
        "a worktree resolves to the common folder's hooks"
      )
      eq(
        hooks._hooks_dir(base .. "/sub"),
        main .. "/.git/modules/sub/hooks",
        "a submodule without commondir uses its own git dir"
      )
      eq(hooks._hooks_dir(base .. "/broken"), nil, "a broken .git file has no hooks folder")
      eq(
        hooks._hooks_dir(base .. "/plain"),
        nil,
        "no .git, no hooks folder (no walk up to a parent repo)"
      )
    end)
    vim.system = saved_system
    ok(done_ok, "hooks_dir ran without a git process: " .. tostring(err))
    eq(started, {}, "hooks_dir started no process")
  end

  -- real install.sh through the same bash the command uses
  local bash = require("lib.nvim.cross.bash").find()
  if not bash or vim.fn.executable("git") ~= 1 then
    print("n/a  no bash or git: skipping the real install.sh run")
    return
  end
  local repo = base .. "/real"
  vim.fn.mkdir(repo, "p")
  vim.system({ "git", "-C", repo, "init", "-q" }):wait()
  -- Like the machines that ran setup-claude-code.ps1: a global core.hooksPath at a shared folder. The hooks must
  -- land in the repo's own .git/hooks and leave that shared folder alone. The real global config is hidden.
  local shared = base .. "/shared-hooks"
  vim.fn.mkdir(shared, "p")
  H.write(base .. "/gitconfig", "[core]\n\thooksPath = " .. shared .. "\n")
  local repos_dir = vim.env.REPOS_DIR
  vim.env.GIT_CONFIG_GLOBAL = base .. "/gitconfig"
  local done, result
  vim.env.REPOS_DIR = base
  -- The large-files script is gitsuite.nvim's: a stand-in checkout it can be found in.
  vim.fn.mkdir(base .. "/gs/scripts/hooks", "p")
  H.write(base .. "/gs/scripts/hooks/pre-commit-large-files.sh", "#!/usr/bin/env bash\nexit 0\n")
  vim.env.GITSUITE_NVIM_DIR = base .. "/gs"
  hooks.install({ "real" }, function(installed, problems)
    done, result = true, { installed = installed, problems = problems }
  end)
  ok(
    vim.wait(20000, function()
      return done
    end, 50),
    "install finished"
  )
  eq(result.problems, {}, "no problems on a fresh repo")
  eq(result.installed, 2, "pre-commit and commit-msg installed")
  local state = hooks.repo_state("real", function(hook)
    return H.read(repo .. "/.git/hooks/" .. hook)
  end)
  eq(state, "ok", "the repo reads as ok afterwards")
  eq(vim.fn.glob(shared .. "/*", false, true), {}, "the shared hooksPath folder is left alone")
  ok(
    H.read(repo .. "/.git/hooks/pre-commit")
      :find("/gs/scripts/hooks/pre-commit-large-files.sh", 1, true),
    "the pre-commit hook calls gitsuite.nvim's script"
  )

  -- Without gitsuite.nvim the pre-commit hook is not installed, and that is said (the other hook still is).
  local lone = base .. "/lone"
  vim.fn.mkdir(lone, "p")
  vim.system({ "git", "-C", lone, "init", "-q" }):wait()
  vim.env.GITSUITE_NVIM_DIR = base .. "/nowhere"
  vim.env.REPOS_DIR = base .. "/nowhere"
  local run = vim
    .system({ bash, vim.fn.getcwd() .. "/scripts/git-hooks/install.sh", lone }, { text = true })
    :wait()
  eq(run.code, 1, "no gitsuite.nvim: install.sh reports a problem")
  ok(
    (run.stderr or ""):find("gitsuite.nvim not found", 1, true),
    "and names it: " .. tostring(run.stderr)
  )
  eq(vim.uv.fs_stat(lone .. "/.git/hooks/pre-commit"), nil, "no pre-commit hook without the script")
  vim.env.GITSUITE_NVIM_DIR = nil
  vim.env.GIT_CONFIG_GLOBAL = nil
  vim.env.REPOS_DIR = repos_dir -- the specs after this one look for the plugins there
end
