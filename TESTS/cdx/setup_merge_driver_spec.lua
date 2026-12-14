-- TESTS/cdx/setup_merge_driver_spec.lua -- both setup-claude-code scripts install the merge driver of the vault's
-- generated index (`tasks merge-driver install --vault=<tasks-vault>`, tasks.nvim vault_merge.lua). The step is cut
-- out of each script and run on its own (bash under `set -euo pipefail`, PowerShell under ErrorActionPreference
-- Stop, as in the scripts) against temp fixtures: a fake tasks.lua records how it was called. It runs only when the
-- vault's HEAD already has the .gitattributes lines (else `install` would write them uncommitted into the shared
-- working tree), and it never fails the setup: a missing tasks.nvim or vault, an unpulled vault, a failing install
-- only print a line. Whether the config really lands on a second machine stays a hand run (vault task tag
-- needs-live-test). The vault hooks step after it (`tasks hook install`, then `tasks hook status`) is cut out and run
-- the same way: it never fails the setup either, and a status that is not all green only warns. It also sets the
-- vault-local alias `git tp` to `tasks push --attempts=5` (git cannot alias `push` itself).

return function(H)
  local ok, eq, has = H.ok, H.eq, H.has

  -- From this file, not stdpath("config"): in a worktree that is the main checkout.
  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local cdx = root .. "/docs/NOTES/CDX"

  local ps1 = H.read(cdx .. "/setup-claude-code.ps1") or ""
  local sh = H.read(cdx .. "/setup-claude-code.sh") or ""

  -- The step as each script has it.
  local function cut(body, from, to_pat, after)
    local s = body:find(from, 1, true)
    ok(s, "the step starts with " .. from)
    local e = body:find(to_pat, body:find(after, s or 1, true) or s or 1, true)
    ok(e, "the step ends before " .. to_pat)
    return body:sub(s or 1, (e or #body) - 1)
  end
  local blocks = {
    sh = cut(sh, 'TASKS_DRIVER="', "\nfi\n", "merge-driver install") .. "\nfi\n",
    ps1 = cut(ps1, "$tasksDriver = ", "\n# Vault-Hooks", "merge-driver install"),
  }
  -- The hooks step; it reuses the driver path the merge step set, so the cut puts that line first.
  local hooks = {
    sh = 'TASKS_DRIVER="${REPOS_DIR_VALUE:+$REPOS_DIR_VALUE/tasks.nvim/scripts/tasks.lua}"\n'
      .. cut(sh, 'echo "[git] Vault-Hooks', "\nfi\n", "hook status")
      .. "\nfi\n",
    ps1 = "$tasksDriver = Join-Path $reposDir 'tasks.nvim/scripts/tasks.lua'\n"
      .. cut(ps1, 'Write-Host "`n[git] Vault-Hooks', "\n# WKDBook-Tricentis", "hook status"),
  }
  for kind, block in pairs(hooks) do
    has(block, "hook install", kind .. ": calls hook install")
    has(block, "hook status", kind .. ": shows hook status")
    ok(
      not block:find("merge-driver", 1, true),
      kind .. ": the hooks step is apart from the merge step"
    )
  end
  for kind, block in pairs(blocks) do
    has(block, "merge-driver install", kind .. ": calls merge-driver install")
    has(block, "--vault=", kind .. ": names the vault")
    has(block, "merge=tasks-index", kind .. ": checks the vault's HEAD for the attribute")
  end
  ok(
    not blocks.ps1:find("isWorkstation", 1, true) and not blocks.sh:find("MACHINE_ROLE", 1, true),
    "the driver is installed on every machine, the workstation too"
  )

  -- The name the scripts look for is the one tasks.nvim writes.
  local repos = os.getenv("REPOS_DIR")
  local vm = repos and H.read(repos .. "/tasks.nvim/lua/tasks_nvim/vault_merge.lua")
  if vm then
    has(vm, 'M.NAME = "tasks-index"', "tasks.nvim names the driver tasks-index")
  else
    print("  n/a  tasks.nvim is not checked out under $REPOS_DIR: driver name not compared")
  end

  if vim.fn.executable("git") ~= 1 or vim.fn.executable("nvim") ~= 1 then
    print("  n/a  git or nvim missing: the step is not run")
    return
  end

  local base = vim.fs.normalize(H.tmpdir())
  local gitcfg = base .. "/gitconfig"
  H.write(gitcfg, "")
  local env = {
    GIT_CONFIG_GLOBAL = gitcfg,
    GIT_CONFIG_NOSYSTEM = "1",
    GIT_AUTHOR_NAME = "t",
    GIT_AUTHOR_EMAIL = "t@example.invalid",
    GIT_COMMITTER_NAME = "t",
    GIT_COMMITTER_EMAIL = "t@example.invalid",
  }
  local function git(cwd, ...)
    local res = vim.system({ "git", ... }, { cwd = cwd, env = env, text = true }):wait()
    eq(res.code, 0, "git " .. table.concat({ ... }, " ") .. ": " .. (res.stderr or ""))
  end

  -- states: "none" = no tasks.nvim; "empty" = vault without a commit; "old" = HEAD without the attribute;
  -- "ready" = HEAD with it
  local n = 0
  local function fixture(state)
    n = n + 1
    local dir = base .. "/repos" .. n
    local vault = dir .. "/tasks-vault"
    vim.fn.mkdir(vault, "p")
    git(vault, "init", "-q", "-b", "main")
    if state ~= "none" then
      H.write(
        dir .. "/tasks.nvim/scripts/tasks.lua",
        table.concat({
          'local f = assert(io.open(os.getenv("FAKE_LOG"), "a"))',
          'f:write(table.concat(arg, " "), "\\n")',
          "f:close()",
          'os.exit(tonumber(os.getenv("FAKE_EXIT") or "0"))',
        }, "\n")
      )
    end
    if state == "old" or state == "ready" then
      local attrs = "* text=auto eol=lf\n"
      if state == "ready" then
        attrs = attrs .. "*/ROADMAP/TASKS.md merge=tasks-index\n"
      end
      H.write(vault .. "/.gitattributes", attrs)
      git(vault, "add", ".gitattributes")
      git(vault, "commit", "-q", "-m", "fixture")
    end
    return dir, vault
  end

  local runners = {}
  local bash = vim.fn.has("win32") == 1 and "C:/Program Files/Git/bin/bash.exe"
    or vim.fn.exepath("bash")
  if bash ~= "" and vim.fn.executable(bash) == 1 then
    runners.sh = function(dir, vault, block)
      local file = base .. "/step" .. n .. ".sh"
      H.write(
        file,
        ("set -euo pipefail\nREPOS_DIR_VALUE='%s'\nVAULT_ROOT='%s'\n%s"):format(
          dir,
          vault,
          block or blocks.sh
        )
      )
      return { bash, file }
    end
  else
    print("  n/a  no POSIX bash: the sh step is not run")
  end
  local pwsh = vim.fn.executable("pwsh") == 1 and "pwsh"
    or vim.fn.executable("powershell") == 1 and "powershell"
  if pwsh then
    runners.ps1 = function(dir, vault, block)
      local file = base .. "/step" .. n .. ".ps1"
      H.write(
        file,
        ("$ErrorActionPreference = 'Stop'\n$reposDir = '%s'\n$vaultRoot = '%s'\n%s\n"):format(
          dir,
          vault,
          block or blocks.ps1
        )
      )
      return { pwsh, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", file }
    end
  else
    print("  n/a  no PowerShell: the ps1 step is not run")
  end

  for kind, argv_of in pairs(runners) do
    local function run(state, fake_exit, block)
      local dir, vault = fixture(state)
      local log = base .. "/log" .. n
      local res = vim
        .system(argv_of(dir, vault, block), {
          env = vim.tbl_extend("force", env, { FAKE_LOG = log, FAKE_EXIT = fake_exit or "0" }),
          text = true,
        })
        :wait()
      local out = (res.stdout or "") .. (res.stderr or "")
      eq(res.code, 0, kind .. " " .. state .. ": the step never fails the setup: " .. out)
      return out, H.read(log), vault
    end

    local out, called = run("none")
    has(out, "tasks.nvim fehlt", kind .. ": without tasks.nvim it says so")
    eq(called, nil, kind .. ": without tasks.nvim nothing is called")

    out, called = run("empty")
    has(out, "Vault pullen", kind .. ": a vault without a commit is not touched")
    eq(called, nil, kind .. ": no install in an empty vault")

    local vault
    out, called, vault = run("old")
    has(out, "Vault pullen", kind .. ": an unpulled vault (HEAD without the attribute) is named")
    eq(called, nil, kind .. ": no install that would write .gitattributes into the working tree")
    eq(
      H.read(vault .. "/.gitattributes"),
      "* text=auto eol=lf\n",
      kind .. ": the vault's .gitattributes is untouched"
    )

    out, called, vault = run("ready")
    eq(
      vim.trim(called or ""),
      "merge-driver install --vault=" .. vault,
      kind .. ": install is called for the vault: " .. out
    )

    out, called = run("ready", "1")
    ok(called, kind .. ": install was called")
    has(out, "nicht installiert", kind .. ": a failing install only warns")

    local hook = hooks[kind]
    out, called = run("none", nil, hook)
    has(out, "tasks.nvim fehlt", kind .. " hooks: without tasks.nvim it says so")
    eq(called, nil, kind .. " hooks: without tasks.nvim nothing is called")

    out, called, vault = run("ready", nil, hook)
    eq(
      vim.trim((called or ""):gsub("\r", "")),
      "hook install --vault=" .. vault .. "\nhook status --vault=" .. vault,
      kind .. " hooks: install, then status, for the vault: " .. out
    )
    -- `git tp` = tasks push, with the full path of tasks.nvim's bin/tasks beside the driver
    local alias = vim
      .system({ "git", "-C", vault, "config", "--local", "--get", "alias.tp" }, { env = env, text = true })
      :wait()
    eq(
      vim.trim((alias.stdout or ""):gsub("\\", "/")),
      "!'" .. vim.fs.dirname(vault) .. "/tasks.nvim/bin/tasks' push --attempts=5",
      kind .. " hooks: git tp is tasks push in the vault clone"
    )
    has(out, "git tp = tasks push", kind .. " hooks: and the step says so")

    out, called = run("ready", "1", hook)
    has(called or "", "hook status", kind .. " hooks: status runs even when install failed")
    has(out, "nicht vollstaendig", kind .. " hooks: a status that is not green only warns")
  end
end
