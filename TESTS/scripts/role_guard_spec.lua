-- TESTS/scripts/role_guard_spec.lua -- the PowerShell scripts that must not act on the workstation:
-- private only when NVIM_MACHINE_ROLE is empty or "default", any other value locks them. Only the
-- part of each script up to its role guard runs (a marker line ends it), so nothing is installed,
-- started or scheduled, whatever the guard answers.

local spec_dir = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
local root = vim.fs
  .normalize(vim.fn.fnamemodify(vim.fs.dirname(vim.fs.dirname(spec_dir)), ":p"))
  :gsub("/$", "")

local MARK = "# role guard ends here"
local PASSED = 99

-- script -> the arguments it needs to reach its guard, and the exit code of a refusal
local SCRIPTS = {
  { name = "install-latest.ps1", args = {}, refused = 2 },
  { name = "rauchmelder.ps1", args = {}, refused = 2 },
  { name = "runners.ps1", args = { "status" }, refused = 2 },
  { name = "runner_service.ps1", args = { "status" }, refused = 2 },
  { name = "runner_window_guard.ps1", args = { "-Report" }, refused = 0 },
}

local ROLES = {
  { value = "", private = true },
  { value = " Default ", private = true },
  { value = "workstation", private = false },
  { value = "WorkStation ", private = false },
  { value = "wrkstation", private = false, unknown = true },
}

return function(H)
  local eq, has, lacks, ok = H.eq, H.has, H.lacks, H.ok

  if vim.fn.executable("pwsh") ~= 1 then
    print("n/a  pwsh is not installed")
    return
  end

  local dir = H.tmpdir()
  for _, script in ipairs(SCRIPTS) do
    local lines = vim.fn.readfile(root .. "/scripts/" .. script.name)
    local head, found = {}, false
    for _, line in ipairs(lines) do
      head[#head + 1] = (line:gsub("\r$", ""))
      if line:find(MARK, 1, true) then
        found = true
        break
      end
    end
    ok(found, script.name .. ": the line that ends the role guard is there")
    head[#head + 1] = "exit " .. PASSED
    local path = dir .. "/" .. script.name
    vim.fn.writefile(head, path)

    for _, role in ipairs(ROLES) do
      local argv = { "pwsh", "-NoProfile", "-NonInteractive", "-File", path }
      vim.list_extend(argv, script.args)
      local run = vim
        .system(argv, {
          text = true,
          -- the parameter defaults read the two folders, which a Linux runner does not have
          env = {
            NVIM_MACHINE_ROLE = role.value,
            CLAUDECODE = "",
            USERPROFILE = dir,
            LOCALAPPDATA = dir,
          },
        })
        :wait(60000)
      local out = (run.stdout or "") .. (run.stderr or "")
      local what = ("%s with role %q: %s"):format(script.name, role.value, out)
      eq(run.code, role.private and PASSED or script.refused, what)
      if role.unknown then
        has(out, "unknown NVIM_MACHINE_ROLE 'wrkstation'", what)
      else
        lacks(out, "unknown NVIM_MACHINE_ROLE", what)
      end
    end
  end
end
