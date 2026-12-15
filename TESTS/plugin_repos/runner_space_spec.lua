-- TESTS/plugin_repos/runner_space_spec.lua -- scripts/runner_space.ps1: the free room of the runner jobs is read on
-- the drive the root really lives on (the target of a junction, not the drive of the link), and `runners.ps1 status`
-- prints a `space:` line below -MinFreeGB.

---@param H table
return function(H)
  local eq, ok = H.eq, H.ok
  if vim.fn.has("win32") ~= 1 or vim.fn.executable("pwsh") ~= 1 then
    print("n/a  not Windows or pwsh is not on PATH")
    return
  end
  local script = vim.fs.joinpath(vim.fn.getcwd(), "scripts", "runner_space.ps1")
  ok(vim.uv.fs_stat(script) ~= nil, "the spec runs from the root of the config")

  ---@param body string
  ---@return string[]
  local function ps(body)
    local done = vim
      .system(
        { "pwsh", "-NoProfile", "-NonInteractive", "-Command", ". '" .. script .. "'; " .. body },
        { text = true }
      )
      :wait(60000)
    eq(done.code, 0, tostring(done.stderr))
    return vim.split(vim.trim((done.stdout:gsub("\r", ""))), "\n", { trimempty = true })
  end

  local base = vim.fn.tempname()
  local target = vim.fs.joinpath(base, "real")
  local link = vim.fs.joinpath(base, "link")
  vim.fn.mkdir(target, "p")
  ps(("New-Item -ItemType Junction -Path '%s' -Target '%s' | Out-Null"):format(link, target))

  eq(
    vim.fs.normalize(ps(("Resolve-RunnerRoot '%s'"):format(link))[1]):lower(),
    vim.fs.normalize(target):lower(),
    "a junction resolves to its target"
  )
  eq(
    vim.fs.normalize(ps(("Resolve-RunnerRoot '%s'"):format(target))[1]):lower(),
    vim.fs.normalize(target):lower(),
    "a plain folder is itself"
  )
  eq(
    ps(("$null -eq (Get-RunnerSpace '%s')"):format(base .. "\\nope"))[1],
    "True",
    "a missing root gives no reading"
  )
  local line =
    ps(("$s = Get-RunnerSpace '%s'; '{0} {1}' -f $s.Drive, ($s.FreeGB -ge 0)"):format(link))[1]
  ok(line and line:match("^%a:\\ True$"), "drive and free GB of the root: " .. tostring(line))
  vim.fn.delete(base, "rf")
end
