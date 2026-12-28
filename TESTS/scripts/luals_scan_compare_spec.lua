-- TESTS/scripts/luals_scan_compare_spec.lua -- scripts/luals-scan/compare.py on made-up scan passes: the totals of one
-- pass, the delta of two (worse beyond the noise, small moves marked as noise) and a pass that is not there.

---@param H table
return function(H)
  local eq, ok = H.eq, H.ok
  local script = vim.fs.joinpath(vim.fn.getcwd(), "scripts", "luals-scan", "compare.py")

  -- the Windows Store stubs for `python`/`python3` are executables that only print a hint
  local python
  for _, name in ipairs({ "python3", "python" }) do
    if
      vim.fn.executable(name) == 1
      and vim.system({ name, "--version" }, { text = true }):wait(20000).code == 0
    then
      python = name
      break
    end
  end
  if not python then
    print("n/a  compare.py needs Python")
    return
  end

  local work = vim.fn.tempname()

  ---@param pass string
  ---@param workspace string
  ---@param findings string  # the JSON LuaLS writes for the workspace
  local function write(pass, workspace, findings)
    local dir = vim.fs.joinpath(work, "out", pass)
    vim.fn.mkdir(dir, "p")
    vim.fn.writefile({ findings }, vim.fs.joinpath(dir, workspace .. ".json"))
  end

  ---@param code string
  ---@param n integer
  ---@return string
  local function report(code, n)
    local list = {}
    for i = 1, n do
      list[i] = { code = code }
    end
    return vim.json.encode({ ["file:///x.lua"] = list })
  end

  ---@param ... string
  ---@return integer code, string out
  local function compare(...)
    local done = vim
      .system({ python, script, ... }, { text = true, env = { LUALS_SCAN_DIR = work } })
      :wait(60000)
    return done.code, ((done.stdout or "") .. (done.stderr or "")):gsub("\r", "")
  end

  write("before", "worse.nvim", report("need-check-nil", 1))
  write("before", "noisy.nvim", report("param-type-mismatch", 5))
  write("before", "clean.nvim", "{}")
  write("after", "worse.nvim", report("need-check-nil", 13))
  write("after", "noisy.nvim", report("param-type-mismatch", 3))
  write("after", "clean.nvim", "[]")

  local code, out = compare("after")
  eq(code, 0, out)
  ok(out:match("\nTOTAL%s+16\n") or out:match("^TOTAL%s+16\n"), "the total of a pass: " .. out)
  ok(not out:find("clean.nvim", 1, true), "a clean workspace is not listed: " .. out)
  ok(out:match("need%-check%-nil%s+13\n"), "the count per rule: " .. out)

  code, out = compare("before", "after")
  eq(code, 0, out)
  ok(
    out:match("worse%.nvim%s+1%s+13%s+%+12  <%-%- worse"),
    "a rise beyond the noise is worse: " .. out
  )
  ok(out:match("noisy%.nvim%s+5%s+3%s+%-2  <%-%- within noise"), "a small move is noise: " .. out)
  ok(out:find("\nworse: worse.nvim\n", 1, true) ~= nil, "the worse ones are named: " .. out)
  ok(out:match("TOTAL%s+6%s+16%s+%+10"), "the totals of both passes: " .. out)

  code, out = compare("before", "no-such-pass")
  ok(
    code ~= 0 and out:find("no such pass", 1, true) ~= nil,
    "a pass that is not there fails: " .. out
  )

  vim.fn.delete(work, "rf")
end
