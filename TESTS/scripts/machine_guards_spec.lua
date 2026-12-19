-- TESTS/scripts/machine_guards_spec.lua -- the machine rules in scripts/: rauchmelder.ps1 and runners.ps1 refuse on the
-- Tricentis workstation (NVIM_MACHINE_ROLE=workstation, exit 2, FALCON-11/MASCHINE-02), and the scripts that keep a log or a
-- working folder put it under $XDG_STATE_HOME, never under %LOCALAPPDATA% (MASCHINE-08). Nothing is installed or started:
-- a refusal runs before anything else, and the positive case ends at the first check of the environment.

---@param H table
return function(H)
  local eq, ok = H.eq, H.ok
  local root = vim.fn.getcwd()

  ---@param rel string
  ---@return string
  local function read(rel)
    local f = assert(io.open(vim.fs.joinpath(root, rel), "rb"))
    local text = f:read("*a")
    f:close()
    return text
  end

  -- no log or working folder below %LOCALAPPDATA%
  for _, rel in ipairs({
    "scripts/rauchmelder.ps1",
    "scripts/luals-scan/scan.sh",
    "scripts/luals-scan/compare.py",
  }) do
    local code = read(rel):gsub("[^\n]*MASCHINE%-08[^\n]*", "") -- the comment that names the rule may name the folder
    local live = {}
    for line in code:gmatch("[^\n]+") do
      if not line:match("^%s*#") and line:find("LOCALAPPDATA", 1, true) then
        live[#live + 1] = line
      end
    end
    eq(live, {}, rel .. " does not write below %LOCALAPPDATA%")
    ok(read(rel):find("XDG_STATE_HOME", 1, true) ~= nil, rel .. " names $XDG_STATE_HOME")
  end
  ok(
    vim.uv.fs_stat(vim.fs.joinpath(root, "scripts", "clipboard-monitor.ps1")) == nil,
    "clipboard-monitor.ps1 is gone"
  )

  if vim.fn.has("win32") ~= 1 or vim.fn.executable("pwsh") ~= 1 then
    print("n/a  the guards are PowerShell scripts (Windows with pwsh)")
    return
  end

  ---@param args string[]
  ---@param role string
  ---@return integer code, string out
  local function pwsh(args, role)
    local cmd = { "pwsh", "-NoProfile", "-NonInteractive", "-File" }
    vim.list_extend(cmd, args)
    -- REPOS_DIR/NVIM_CONFIG_DIR empty: a script that gets past the guard ends at its own environment check
    local done = vim
      .system(cmd, {
        text = true,
        env = { NVIM_MACHINE_ROLE = role, REPOS_DIR = "", NVIM_CONFIG_DIR = "" },
      })
      :wait(120000)
    return done.code, (done.stdout or "") .. (done.stderr or "")
  end

  local rauch = vim.fs.joinpath(root, "scripts", "rauchmelder.ps1")
  local runners = vim.fs.joinpath(root, "scripts", "runners.ps1")

  -- positive control: a private machine passes the guard (and meets the next check, so the message differs)
  local code, out = pwsh({ rauch }, "default")
  eq(code, 2, "rauchmelder without REPOS_DIR ends at its environment check")
  ok(out:find("must be set", 1, true) ~= nil, "... and says so: " .. out)
  ok(out:find("workstation", 1, true) == nil, "a private machine is not refused as the workstation")

  for _, mode in ipairs({ {}, { "-Install" }, { "-Uninstall" } }) do
    local args = { rauch }
    vim.list_extend(args, mode)
    code, out = pwsh(args, "Workstation") -- the case does not matter
    eq(code, 2, "rauchmelder " .. table.concat(mode, " ") .. " refuses on the workstation")
    ok(out:find("not on the workstation", 1, true) ~= nil, "... with the reason: " .. out)
  end

  for _, action in ipairs({ "status", "start", "ensure", "stop", "check" }) do
    code, out = pwsh({ runners, action }, "workstation")
    eq(code, 2, "runners.ps1 " .. action .. " refuses on the workstation")
    ok(out:find("no runner runs there", 1, true) ~= nil, "... with the reason: " .. out)
  end

  -- positive control: on a private machine `check` is not refused as the workstation
  out = select(
    2,
    pwsh(
      { runners, "status", "x", "-Root", vim.fs.joinpath(vim.fn.tempname() .. "-none") },
      "default"
    )
  )
  ok(
    out:find("no runner runs there", 1, true) == nil,
    "runners.ps1 on a private machine is not refused: " .. out
  )
end
