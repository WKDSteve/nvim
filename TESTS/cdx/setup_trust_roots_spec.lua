-- TESTS/cdx/setup_trust_roots_spec.lua -- setup-claude-code.ps1 completes TESTING_TRUST_ROOTS instead of leaving a set
-- list alone: $REPOS_DIR, the nvim config and the Claude app's worktree folder are appended when missing, existing
-- entries stay, no duplicates (case and a trailing \ or / ignored). The worktree folder comes from the app's
-- claude_desktop_config.json and is added only when it names an existing folder. Merge-TrustRoots and
-- Get-ClaudeWorktreeRoot are cut out of the script and run with pwsh against temp files.

return function(H)
  local eq, ok, has = H.eq, H.ok, H.has
  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local ps1 = H.read(root .. "/docs/NOTES/CDX/setup-claude-code.ps1") or ""

  has(
    ps1,
    "Merge-TrustRoots $trustRoots @($reposDir, $nvimConfig, $worktreeRoot)",
    "the script merges the repos root, the config and the app's worktree folder into the set list"
  )
  ok(
    not ps1:find("'TESTING_TRUST_ROOTS' -value $reposDir", 1, true),
    "a set list is no longer replaced by or left without $REPOS_DIR alone"
  )
  ok(
    not ps1:find("[\"']%a:\\ClaudeWorktrees") and not ps1:find("%$worktreeRoot%s*=%s*[\"']"),
    "the worktree folder is not a fixed path"
  )

  local s = ps1:find("function Get-ClaudeWorktreeRoot", 1, true)
  ok(s, "the script defines Get-ClaudeWorktreeRoot")
  local e = ps1:find("\n$appConfigs = ", s or 1, true)
  ok(e, "the functions end before the step uses them")
  local fns = ps1:sub(s or 1, e or #ps1)
  has(fns, "function Merge-TrustRoots", "Merge-TrustRoots sits between them")

  if vim.fn.executable("pwsh") ~= 1 then
    print("  n/a  pwsh missing: the functions are not run")
    return
  end
  local function run(body)
    local done = vim
      .system(
        { "pwsh", "-NoProfile", "-NonInteractive", "-Command", fns .. "\n" .. body },
        { text = true }
      )
      :wait(60000)
    eq(done.code, 0, tostring(done.stderr))
    return vim.trim((done.stdout:gsub("\r", "")))
  end
  ---@param current string
  ---@param wanted string PowerShell array body
  local function merge(current, wanted)
    return run(("Merge-TrustRoots '%s' @(%s)"):format(current, wanted))
  end

  eq(
    merge(
      [[B:\repos;D:\ClaudeWorktrees]],
      [['b:\REPOS\', 'C:\Users\x\AppData\Local\nvim', 'd:\claudeworktrees']]
    ),
    [[B:\repos;D:\ClaudeWorktrees;C:\Users\x\AppData\Local\nvim]],
    "only the missing root is appended; case and a trailing backslash do not make a new entry"
  )
  eq(
    merge([[E:\repos;X:\other\]], [['E:\repos', $null, '']]),
    [[E:\repos;X:\other\]],
    "nothing missing: the list comes back unchanged, foreign entries included"
  )
  eq(
    merge("", [['B:\repos', 'C:\nvim', 'D:\wt']]),
    [[B:\repos;C:\nvim;D:\wt]],
    "an unset list gets all own roots"
  )
  eq(
    merge([[B:\repos;;C:/nvim/]], [['C:/nvim', 'D:\wt']]),
    [[B:\repos;C:/nvim/;D:\wt]],
    "empty entries go, a trailing slash counts like a backslash"
  )

  local base = H.tmpdir()
  local wt = base .. "/worktrees"
  vim.fn.mkdir(wt, "p")
  local function cfg(name, body)
    local p = base .. "/" .. name
    H.write(p, body)
    return p
  end
  local function json_path(p)
    return vim.json.encode({ preferences = { chillingSlothLocation = { customPath = p } } })
  end
  local good = cfg("good.json", json_path(wt))
  local gone = cfg("gone.json", json_path(base .. "/missing-folder"))
  local broken = cfg("broken.json", "{ not json")
  local nokey = cfg("nokey.json", '{"preferences":{}}')
  local function find(...)
    local list = {}
    for _, p in ipairs({ ... }) do
      list[#list + 1] = "'" .. p .. "'"
    end
    return run(
      ("$r = Get-ClaudeWorktreeRoot @(%s); if ($null -eq $r) { 'NONE' } else { $r }"):format(
        table.concat(list, ", ")
      )
    )
  end
  eq(vim.fs.normalize(find(good)), vim.fs.normalize(wt), "the folder the app names")
  eq(find(gone), "NONE", "a folder that does not exist is not added")
  eq(find(broken), "NONE", "an unreadable file adds nothing")
  eq(find(nokey), "NONE", "no worktree setting adds nothing")
  eq(find(base .. "/absent.json"), "NONE", "no app config adds nothing")
  eq(
    vim.fs.normalize(find(base .. "/absent.json", broken, good)),
    vim.fs.normalize(wt),
    "the first config that names a folder wins"
  )
end
