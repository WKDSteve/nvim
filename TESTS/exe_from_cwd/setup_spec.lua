-- TESTS/exe_from_cwd/setup_spec.lua -- on Windows a program in the current directory does not start by its bare name, and
-- init.lua sees to that before it starts anything.

return function(H)
  local eq, ok = H.eq, H.ok

  local init = table.concat(vim.fn.readfile("init.lua"), "\n")
  local call = init:find('require("config.exe_from_cwd").setup()', 1, true)
  local first_start = init:find("vim%.fn%.system") or init:find("vim%.system")
  ok(
    call ~= nil and first_start ~= nil and call < first_start,
    "init.lua sets it before the first program"
  )

  if vim.fn.has("win32") ~= 1 then
    print("n/a  only Windows looks in the current directory")
    return
  end

  local NAME = "NoDefaultCurrentDirectoryInExePath"
  local saved, cwd = vim.env[NAME], vim.fn.getcwd()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ "@exit /b 0" }, dir .. "/exe-from-cwd-probe.cmd")

  -- loaded before the folder changes: the path of the modules is a relative one
  local setup = require("config.exe_from_cwd").setup

  ---@return boolean
  local function starts()
    local ran, job = pcall(vim.system, { "exe-from-cwd-probe.cmd" })
    return ran and job:wait(10000).code == 0
  end

  local done, err = pcall(function()
    vim.fn.chdir(dir)
    vim.env[NAME] = nil
    ok(starts(), "without the variable the current directory counts")
    setup()
    eq(starts(), false, "with it, it does not")
    vim.env[NAME] = "0"
    setup()
    eq(vim.env[NAME], "0", "a value that is there stays")
  end)

  vim.fn.chdir(cwd)
  vim.env[NAME] = saved
  vim.fn.delete(dir, "rf")
  if not done then
    error(err, 0)
  end
end
