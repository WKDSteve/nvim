-- TESTS/cdx/setup_vault_hook_spec.lua -- both setup-claude-code scripts install the pre-push hook of the tasks-vault
-- with `testing ci hook install --run=push --verify=fast --snapshot` on every machine (on the workstation the hook
-- itself runs only the land guard). `--auto-trust` is Stefan's, given once per clone by hand: the scripts pass it on
-- only when the installed hook (<git-common-dir>/hooks/pre-push) already has it (`trust_pushed`), never grant it and
-- never take it back. The step is cut out of each script and run on its own (bash under `set -euo pipefail`,
-- PowerShell under ErrorActionPreference Stop) against temp fixtures: a fake testing.lua records how it was called.

return function(H)
  local ok, eq, has, lacks = H.ok, H.eq, H.has, H.lacks

  -- From this file, not stdpath("config"): in a worktree that is the main checkout.
  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local cdx = root .. "/docs/NOTES/CDX"

  local ps1 = H.read(cdx .. "/setup-claude-code.ps1") or ""
  local sh = H.read(cdx .. "/setup-claude-code.sh") or ""

  local function cut(body, from, to_pat, after)
    local s = body:find(from, 1, true)
    ok(s, "the step starts with " .. from)
    local e = body:find(to_pat, body:find(after, s or 1, true) or s or 1, true)
    ok(e, "the step ends before " .. to_pat)
    return body:sub(s or 1, (e or #body) - 1)
  end
  local blocks = {
    sh = cut(sh, 'VAULT_ROOT="${REPOS_DIR_VALUE', "\nfi\n", "ci hook install") .. "\nfi\n",
    ps1 = cut(ps1, "$vaultRoot = if", "\n# Merge-Treiber tasks-index", "ci hook install"),
  }
  for kind, block in pairs(blocks) do
    has(block, "--run=push", kind .. ": the hook runs the push profile")
    lacks(block, "--run=fast", kind .. ": not the old fast profile")
    ok(
      not block:find("isWorkstation", 1, true) and not block:find("MACHINE_ROLE", 1, true),
      kind .. ": installed on every machine, the hook reads the role itself"
    )
  end

  if vim.fn.executable("git") ~= 1 or vim.fn.executable("nvim") ~= 1 then
    print("  n/a  git or nvim missing: the step is not run")
    return
  end

  local base = vim.fs.normalize(H.tmpdir())
  local env = {
    GIT_CONFIG_NOSYSTEM = "1",
    GIT_AUTHOR_NAME = "t",
    GIT_AUTHOR_EMAIL = "t@example.invalid",
    GIT_COMMITTER_NAME = "t",
    GIT_COMMITTER_EMAIL = "t@example.invalid",
  }
  local plain_cfg = base .. "/gitconfig"
  H.write(plain_cfg, "")
  -- a global core.hooksPath, as setup-claude-code sets it: git looks there, the vault's own hook stays in .git/hooks
  local global_hooks = base .. "/global-hooks"
  vim.fn.mkdir(global_hooks, "p")
  H.write(
    global_hooks .. "/pre-push",
    '#!/bin/sh\nexec "$(git rev-parse --git-common-dir)/hooks/pre-push" "$@"\n'
  )
  local hookspath_cfg = base .. "/gitconfig-hookspath"
  H.write(hookspath_cfg, "[core]\n\thooksPath = " .. global_hooks .. "\n")

  -- hook: nil = none installed; else the text of <vault>/.git/hooks/pre-push
  local n = 0
  local function fixture(o)
    n = n + 1
    local dir = base .. "/repos" .. n
    local vault = dir .. "/tasks-vault"
    vim.fn.mkdir(vault, "p")
    local res = vim
      .system({ "git", "init", "-q", "-b", "main" }, { cwd = vault, env = env, text = true })
      :wait()
    eq(res.code, 0, "git init: " .. (res.stderr or ""))
    if o.testing ~= false then
      H.write(
        dir .. "/testing.nvim/scripts/testing.lua",
        table.concat({
          'local f = assert(io.open(os.getenv("FAKE_LOG"), "ab"))',
          -- one argument per line: an argument list passed on as one string would show
          'f:write(table.concat(arg, "\\n"), "\\n")',
          "f:close()",
        }, "\n")
      )
    end
    if o.hook then
      H.write(vault .. "/.git/hooks/pre-push", o.hook)
    end
    return dir, vault
  end

  local runners = {}
  local bash = vim.fn.has("win32") == 1 and "C:/Program Files/Git/bin/bash.exe"
    or vim.fn.exepath("bash")
  if bash ~= "" and vim.fn.executable(bash) == 1 then
    runners.sh = function(dir)
      local file = base .. "/step" .. n .. ".sh"
      H.write(file, ("set -euo pipefail\nREPOS_DIR_VALUE='%s'\n%s"):format(dir, blocks.sh))
      return { bash, file }
    end
  else
    print("  n/a  no POSIX bash: the sh step is not run")
  end
  local pwsh = vim.fn.executable("pwsh") == 1 and "pwsh"
    or vim.fn.executable("powershell") == 1 and "powershell"
  if pwsh then
    runners.ps1 = function(dir)
      local file = base .. "/step" .. n .. ".ps1"
      H.write(
        file,
        ("$ErrorActionPreference = 'Stop'\n$reposDir = '%s'\n%s\n"):format(dir, blocks.ps1)
      )
      return { pwsh, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", file }
    end
  else
    print("  n/a  no PowerShell: the ps1 step is not run")
  end

  for kind, argv_of in pairs(runners) do
    local function run(o)
      local dir, vault = fixture(o)
      local log = base .. "/log" .. n
      local extra = {
        FAKE_LOG = log,
        GIT_CONFIG_GLOBAL = o.hookspath and hookspath_cfg or plain_cfg,
        NVIM_MACHINE_ROLE = o.role or "",
      }
      -- from another folder: a relative --git-common-dir must be read against the vault
      local res = vim
        .system(argv_of(dir), { cwd = base, env = vim.tbl_extend("force", env, extra), text = true })
        :wait()
      local out = (res.stdout or "") .. (res.stderr or "")
      eq(res.code, 0, kind .. ": the step never fails the setup: " .. out)
      -- Join-Path writes backslashes on Windows
      return (vim.trim(H.read(log) or ""):gsub("\\", "/")), vault, out
    end
    local function want(vault, trust)
      local line = "ci hook install --run=push --verify=fast --snapshot"
        .. (trust and " --auto-trust" or "")
        .. " --root="
        .. vault
      return (line:gsub(" ", "\n"))
    end

    local called, vault = run({})
    eq(called, want(vault, false), kind .. ": a fresh clone gets the push profile, no --auto-trust")

    called, vault = run({ hook = "#!/bin/sh\ntesting_ci --profile=fast --snapshot\n" })
    eq(called, want(vault, false), kind .. ": an old fast hook moves to push, no trust is granted")

    local out
    called, vault, out = run({ hook = "#!/bin/sh\ntrust_pushed() { :; }\n" })
    eq(called, want(vault, true), kind .. ": a hook with --auto-trust keeps it")
    has(out, "--auto-trust bleibt", kind .. ": and says so")

    called, vault = run({ hook = "#!/bin/sh\ntrust_pushed() { :; }\n", hookspath = true })
    eq(
      called,
      want(vault, true),
      kind .. ": with a global core.hooksPath the vault's own hook is read"
    )

    called, vault = run({ role = "workstation" })
    eq(called, want(vault, false), kind .. ": on the workstation too")

    local _
    called, _, out = run({ testing = false })
    eq(called, "", kind .. ": without testing.nvim nothing is called")
    has(out, "testing.nvim fehlt", kind .. ": and it says so")
  end
end
