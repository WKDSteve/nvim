-- TESTS/scripts/ci_status_spec.lua -- scripts/ci_status.sh, the one fleet CI wrapper around `testing ci remote`: the name
-- filter and --red cut the table, every other --option goes through to the adapter and the output is left whole, and the
-- exit code of the adapter is the exit code of the script. A fake testing.lua stands in for the adapter (TESTING_NVIM_DIR).

---@param H table
return function(H)
  local eq, ok = H.eq, H.ok
  local root = vim.fn.getcwd()
  local script = vim.fs.joinpath(root, "scripts", "ci_status.sh")
  ok(vim.uv.fs_stat(script) ~= nil, "the spec runs from the root of the config")

  local bash = "C:/Program Files/Git/bin/bash.exe"
  if vim.fn.has("win32") ~= 1 then
    bash = "bash"
  end
  if vim.fn.executable(bash) ~= 1 then
    print("n/a  no bash to run scripts/ci_status.sh")
    return
  end

  local tmp = vim.fs.normalize(vim.fn.tempname())
  vim.fn.mkdir(tmp .. "/scripts", "p")
  -- the fake adapter prints its own arguments in the header and three rows; exit code 1 (one repo red)
  local f = assert(io.open(tmp .. "/scripts/testing.lua", "wb"))
  f:write([[
print("HEADER " .. table.concat(arg, " "))
print("alpha  ok")
print("beta   FAIL windows")
print("gamma  pending")
os.exit(1)
]])
  f:close()

  ---@param args string[]
  ---@return integer code, string out
  local function run(args)
    local cmd = { bash, script }
    vim.list_extend(cmd, args)
    local done = vim
      .system(cmd, { text = true, env = { REPOS_DIR = tmp, TESTING_NVIM_DIR = tmp } })
      :wait(60000)
    return done.code, ((done.stdout or ""):gsub("\r", ""))
  end

  local code, out = run({})
  eq(code, 1, "the exit code of the adapter comes through")
  ok(
    out:find("alpha", 1, true) and out:find("beta", 1, true) and out:find("gamma", 1, true),
    "no filter: every row"
  )

  out = select(2, run({ "alp" }))
  ok(
    out:find("alpha", 1, true) and not out:find("beta", 1, true),
    "a name filter keeps the matching rows: " .. out
  )

  out = select(2, run({ "--red" }))
  ok(out:find("beta", 1, true) and out:find("gamma", 1, true), "--red keeps FAIL and pending rows")
  ok(not out:find("alpha", 1, true), "--red drops the green row: " .. out)

  code, out = run({ "--json", "--workflow=CI" })
  eq(code, 1, "the exit code comes through with options too")
  ok(out:find("--json --workflow=CI", 1, true) ~= nil, "other options reach the adapter: " .. out)
  ok(out:find("alpha", 1, true) and out:find("beta", 1, true), "and the output is not cut: " .. out)

  vim.fn.delete(tmp, "rf")
end
