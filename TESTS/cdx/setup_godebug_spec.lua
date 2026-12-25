-- TESTS/cdx/setup_godebug_spec.lua -- setup-claude-code.ps1 sets GODEBUG=asyncpreemptoff=1 for the account and keeps what
-- a person put there. Merge-GoDebug is cut out of the script and run on its own; the account is not touched.

return function(H)
  local eq, ok, has = H.eq, H.ok, H.has
  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local ps1 = H.read(root .. "/docs/NOTES/CDX/setup-claude-code.ps1") or ""
  has(ps1, "Set-UserEnvVar -name 'GODEBUG'", "the script sets the variable")
  local s = ps1:find("function Merge-GoDebug", 1, true)
  ok(s, "the script defines Merge-GoDebug")
  local e = ps1:find("\n}\n", s, true) or ps1:find("\r\n}\r\n", s, true)
  ok(e, "the function ends")
  local fn = ps1:sub(s or 1, (e or #ps1) + 2)

  if vim.fn.executable("pwsh") ~= 1 then
    print("  n/a  pwsh missing: the function is not run")
    return
  end
  ---@param current string PowerShell literal of what is set now
  ---@param role string|nil NVIM_MACHINE_ROLE
  local function merged(current, role)
    local cmd = ("%s\nMerge-GoDebug %s '%s'"):format(fn, current, role or "")
    local done = vim
      .system({ "pwsh", "-NoProfile", "-NonInteractive", "-Command", cmd }, { text = true })
      :wait(60000)
    eq(done.code, 0, tostring(done.stderr))
    return vim.trim((done.stdout:gsub("\r", "")))
  end
  eq(merged("$null"), "asyncpreemptoff=1", "not set")
  eq(
    merged("'madvdontneed=1, gctrace=1'"),
    "madvdontneed=1,gctrace=1,asyncpreemptoff=1",
    "the entries of a person stay"
  )
  eq(merged("'gctrace=1,asyncpreemptoff=1'"), "gctrace=1,asyncpreemptoff=1", "a second run")
  eq(merged("$null", "Workstation"), "", "the workstation is left alone")
  eq(merged("$null", "default"), "asyncpreemptoff=1", "a private machine")
  eq(merged("'asyncpreemptoff=0'"), "asyncpreemptoff=0", "switched off by hand stays off")
end
