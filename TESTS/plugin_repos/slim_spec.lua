-- TESTS/plugin_repos/slim_spec.lua -- plugins.personal.core.slim: a personal plugin that lazy clones ("remote")
-- leaves its TESTS/ out of the working tree through git sparse-checkout, without losing its own build step and
-- without lazy seeing local changes (`git ls-files -d -m`, lazy's status check).

return function(H)
  local eq, ok = H.eq, H.ok
  package.loaded["plugins.personal.core.slim"] = nil
  local slim = require("plugins.personal.core.slim")

  -- wrap: composes with every shape of an own build step, once
  local own_fn = function() end
  local cases = {
    { build = nil, want = { slim.narrow, slim.build_file } },
    { build = false, want = slim.narrow },
    { build = "make", want = { slim.narrow, "make" } },
    { build = own_fn, want = { slim.narrow, own_fn } },
    { build = { "a", own_fn }, want = { slim.narrow, "a", own_fn } },
  }
  for i, c in ipairs(cases) do
    local spec = { "WKDSteve/x.nvim", build = c.build }
    slim.wrap(spec)
    eq(spec.build, c.want, "case " .. i)
    slim.wrap(spec)
    eq(spec.build, c.want, "case " .. i .. " stays the same on a second wrap")
  end
  local list = { "a" }
  slim.wrap({ "WKDSteve/x.nvim", build = list })
  eq(list, { "a" }, "the spec's own list is not changed in place")

  -- narrow on a real clone
  if vim.fn.executable("git") ~= 1 then
    print("n/a  git is not on PATH")
    return
  end
  local root = H.tmpdir()
  local function git(dir, args)
    local cmd = {
      "git",
      "-C",
      dir,
      "-c",
      "user.name=t",
      "-c",
      "user.email=t@t",
      "-c",
      "commit.gpgsign=false",
    }
    vim.list_extend(cmd, args)
    local done = vim.system(cmd, { text = true }):wait(60000)
    eq(done.code, 0, table.concat(args, " ") .. ": " .. tostring(done.stderr))
    return vim.trim(done.stdout or "")
  end
  local origin = root .. "/origin"
  vim.fn.mkdir(origin .. "/lua/x", "p")
  vim.fn.mkdir(origin .. "/TESTS/sheets", "p")
  H.write(origin .. "/lua/x/init.lua", "return {}\n")
  H.write(origin .. "/TESTS/x_spec.lua", "return function() end\n")
  H.write(origin .. "/TESTS/sheets/a.sheet.lua", "return {}\n")
  H.write(origin .. "/lua/x/TESTS.lua", "return 1\n") -- only the top-level TESTS/ goes
  git(origin, { "init", "-q", "-b", "main" })
  git(origin, { "add", "." })
  git(origin, { "commit", "-q", "-m", "one" })

  local clone = root .. "/clone"
  local done = vim.system({ "git", "clone", "-q", origin, clone }, { text = true }):wait(60000)
  eq(done.code, 0, tostring(done.stderr))

  ok(slim.narrow({ dir = clone, name = "x.nvim" }), "narrow succeeds")
  eq(vim.fn.isdirectory(clone .. "/TESTS"), 0, "TESTS/ is gone from the working tree")
  ok(vim.uv.fs_stat(clone .. "/lua/x/init.lua") ~= nil, "the code stays")
  ok(vim.uv.fs_stat(clone .. "/lua/x/TESTS.lua") ~= nil, "a nested file named TESTS stays")
  eq(git(clone, { "ls-files", "-d", "-m" }), "", "lazy's status check sees no local change")
  eq(git(clone, { "status", "--porcelain" }), "", "the clone is clean")

  -- a later commit (lazy update) keeps the narrowing
  H.write(origin .. "/TESTS/y_spec.lua", "return function() end\n")
  H.write(origin .. "/lua/x/more.lua", "return 2\n")
  git(origin, { "add", "." })
  git(origin, { "commit", "-q", "-m", "two" })
  git(clone, { "fetch", "-q", "origin" })
  git(clone, { "checkout", "-q", "origin/main" })
  ok(vim.uv.fs_stat(clone .. "/lua/x/more.lua") ~= nil, "the update brings the new code")
  eq(vim.fn.isdirectory(clone .. "/TESTS"), 0, "and no TESTS/")
  eq(git(clone, { "ls-files", "-d", "-m" }), "", "still no local change after the update")

  -- a failure warns and returns false instead of raising
  ok(
    not slim.narrow({ dir = root .. "/missing", name = "missing.nvim" }),
    "a missing clone is a soft failure"
  )

  package.loaded["plugins.personal.core.slim"] = nil
end
