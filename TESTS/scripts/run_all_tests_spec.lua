return function(H)
  -- TESTS/scripts/run_all_tests_spec.lua -- scripts/run_all_tests.lua: the whole run holds ONE slot of the queue of
  -- heavy runs (so another session's suite cannot run between two repos, and its wait does not count into a repo's
  -- timeout), and a red repo names its red cases instead of a bare "RED".
  local eq, ok = H.eq, H.ok
  local script = vim.fs.joinpath(vim.fn.getcwd(), "scripts", "run_all_tests.lua")
  ok(vim.uv.fs_stat(script) ~= nil, "the spec runs from the root of the config")

  rawset(_G, "RUN_ALL_TESTS_AS_LIBRARY", true)
  local lib = dofile(script)
  rawset(_G, "RUN_ALL_TESTS_AS_LIBRARY", nil)
  ok(type(lib) == "table", "loaded as a library, the script runs nothing and returns its pieces")

  -- the red cases of an IR
  local ir = {
    summary = { pass = 2, fail = 2, error = 1, timeout = 1 },
    cases = {
      { id = "TESTS/b_spec.lua::slow", status = "timeout" },
      { id = "TESTS/a_spec.lua::one", status = "pass" },
      { id = "TESTS/a_spec.lua::two", status = "fail" },
      { file = "TESTS/c_spec.lua", status = "error" },
      { id = "TESTS/a_spec.lua::three", status = "skip" },
      { id = "TESTS/a_spec.lua::four", status = "fail" },
    },
  }
  local cases, total = lib.failed_cases(ir, 10)
  eq(total, 4, "fail, error and timeout are red; pass and skip are not")
  eq(cases, {
    "TESTS/a_spec.lua::four (fail)",
    "TESTS/a_spec.lua::two (fail)",
    "TESTS/b_spec.lua::slow (timeout)",
    "TESTS/c_spec.lua (error)",
  }, "each red case by its id (its file without one) and status, sorted")
  local few, all = lib.failed_cases(ir, 2)
  eq(#few, 2, "at most the limit is listed")
  eq(all, 4, "but the count is of all of them")
  eq({ lib.failed_cases({ summary = {} }, 5) }, { {}, 0 }, "an IR without cases has none")

  -- lib.nvim's own runner: its red spec files come from its output
  local own_out = table.concat({
    "ok    a_spec.lua",
    "FAIL  b_spec.lua",
    "      TESTS/b_spec.lua:12: expected 1, got 2",
    "ok    c_spec.lua",
    "FAIL  d_spec.lua",
    "",
    "2 spec(s) failed",
  }, "\n")
  eq({ lib.own_failures(own_out, 10) }, {
    { "b_spec.lua (TESTS/b_spec.lua:12: expected 1, got 2)", "d_spec.lua" },
    2,
  }, "each FAIL line by its file and the error under it")
  eq(
    { lib.own_failures(own_out, 1) },
    { { "b_spec.lua (TESTS/b_spec.lua:12: expected 1, got 2)" }, 2 },
    "at most the limit"
  )

  -- a checkout behind its upstream: a shared checkout that lags main shows reds main has fixed
  if vim.fn.executable("git") ~= 1 then
    print("n/a  git is not on PATH: behind_upstream is not checked")
  else
    local no_hooks = H.tmpdir() -- this machine's global hooks (pre-push guard, trailer strip) stay out
    local function git(dir, args, may_fail)
      local cmd = { "git", "-c", "core.hooksPath=" .. no_hooks, "-C", dir }
      vim.list_extend(cmd, args)
      local res = vim.system(cmd, { text = true }):wait(60000)
      assert(may_fail or res.code == 0, table.concat(cmd, " ") .. ": " .. (res.stderr or ""))
      return vim.trim(res.stdout or "")
    end
    local function commit(dir, name)
      H.write(dir .. "/" .. name, name)
      git(dir, { "add", name })
      git(
        dir,
        { "-c", "user.name=T", "-c", "user.email=t@example.com", "commit", "-q", "-m", name }
      )
    end
    local bare, a, b = H.tmpdir(), H.tmpdir(), H.tmpdir()
    git(bare, { "init", "-q", "--bare", "-b", "main" })
    git(a, { "init", "-q", "-b", "main" })
    git(a, { "remote", "add", "origin", bare })
    commit(a, "one")
    git(a, { "push", "-q", "-u", "origin", "main" })
    git(b, { "clone", "-q", bare, "." })
    commit(a, "two")
    git(a, { "push", "-q" })
    local head_before = git(b, { "rev-parse", "HEAD" })
    eq(
      lib.behind_upstream(b, false),
      0,
      "without --fetch: what the checkout last fetched (nothing new yet)"
    )
    eq(lib.behind_upstream(b, true), 1, "with --fetch: one commit behind its upstream")
    eq(
      git(b, { "rev-parse", "HEAD" }),
      head_before,
      "fetching moved neither the branch nor the working tree"
    )
    eq(lib.behind_upstream(a, false), 0, "a checkout at its upstream is 0 behind")
    eq(lib.behind_upstream(H.tmpdir(), false), nil, "a folder that is no repository: unknown")

    -- --at=origin: the run sees origin/main, never the (stale) shared checkout, and leaves that checkout alone
    commit(a, "three")
    git(a, { "push", "-q" })
    local origin_sha = git(a, { "rev-parse", "HEAD" })
    local b_head, b_status = git(b, { "rev-parse", "HEAD" }), git(b, { "status", "--porcelain" })
    local base = H.tmpdir() .. "/wt"
    local path, sha = lib.origin_worktree(b, "demo.nvim", base)
    ok(path ~= nil, "a worktree at origin/main: " .. tostring(sha))
    path = path or ""
    eq(sha, origin_sha:sub(1, 9), "at the commit of origin/main (fetched first)")
    eq(git(path, { "rev-parse", "HEAD" }), origin_sha, "its HEAD is origin/main")
    ok(vim.uv.fs_stat(path .. "/three") ~= nil, "it holds what only origin/main has")
    ok(vim.uv.fs_stat(b .. "/two") == nil, "the checkout itself did not move")
    eq(git(b, { "rev-parse", "HEAD" }), b_head, "the checkout's HEAD is where it was")
    eq(git(b, { "status", "--porcelain" }), b_status, "and its working tree is untouched")
    eq(
      git(path, { "symbolic-ref", "-q", "--short", "HEAD" }, true),
      "",
      "detached: no branch is made or taken"
    )

    local again = lib.origin_worktree(b, "demo.nvim", base)
    eq(again, path, "a worktree left at the same path (an aborted run) is replaced")
    eq(lib.remove_worktree(b, path), nil, "a clean worktree is removed")
    ok(vim.uv.fs_stat(path) == nil, "and its folder is gone")
    ok(not git(b, { "worktree", "list" }):find("demo.nvim", 1, true), "and git forgot it")

    path = lib.origin_worktree(b, "demo.nvim", base) or ""
    H.write(path .. "/left-by-a-spec", "x")
    local problem = lib.remove_worktree(b, path)
    H.has(problem or "", path, "a worktree the suite left dirty is not forced away, it is named")
    ok(vim.uv.fs_stat(path .. "/left-by-a-spec") ~= nil, "and what is in it stays")
    os.remove(path .. "/left-by-a-spec")
    eq(lib.remove_worktree(b, path), nil, "clean again, it goes")

    local pool = lib.worktree_pool({ ["demo.nvim"] = b }, base)
    local w = pool.get("demo.nvim")
    eq(w.sha, origin_sha:sub(1, 9), "the pool makes the worktree on first use")
    eq(pool.get("demo.nvim").path, w.path, "and hands the same one to every repo that needs it")
    local foreign = pool.get("no-such.nvim")
    ok(
      foreign.external and not foreign.err and not foreign.path,
      "a dependency without a checkout (telescope.nvim) is not ours: test.sh resolves it, no INFRA row"
    )
    eq(pool.drop_all(), {}, "the end of the run removes them all")
    ok(vim.uv.fs_stat(w.path) == nil, "nothing is left of them")

    -- Each run has a folder of its own, below $REPOS_DIR (the trusted root), else the temp folder.
    local repos = H.tmpdir()
    local tmp = H.tmpdir()
    local run1 = lib.origin_base(repos, tmp, "1-100")
    local run2 = lib.origin_base(repos, tmp, "2-100")
    eq(run1, vim.fs.joinpath(repos, ".run_all_tests-origin", "1-100"), "below $REPOS_DIR")
    ok(run1 ~= run2, "two runs: two folders")
    eq(
      lib.origin_base(nil, tmp, "1-100"),
      vim.fs.joinpath(tmp, ".run_all_tests-origin", "1-100"),
      "without $REPOS_DIR: the temp folder"
    )
    eq(
      lib.origin_base(repos .. "/missing", tmp, "1-100"),
      vim.fs.joinpath(tmp, ".run_all_tests-origin", "1-100"),
      "a $REPOS_DIR that is not there: the temp folder"
    )

    -- A run that left its worktree dirty, and one whose folder was deleted behind git's back: the next run is not
    -- held up by either (before, both sat at the one fixed path and every later run was INFRA).
    local first = lib.worktree_pool({ ["demo.nvim"] = b }, run1)
    local left = first.get("demo.nvim")
    ok(left.path ~= nil, "the first run's worktree: " .. tostring(left.err))
    H.write(left.path .. "/left-by-a-spec", "x")
    ok(first.drop_all()[1] ~= nil, "the first run leaves it, dirty")
    local second = lib.worktree_pool({ ["demo.nvim"] = b }, run2)
    local w2 = second.get("demo.nvim")
    ok(w2.path ~= nil, "the next run gets its own worktree: " .. tostring(w2.err))
    vim.fn.delete(w2.path or "", "rf")
    local third = lib.worktree_pool({ ["demo.nvim"] = b }, lib.origin_base(repos, tmp, "3-100"))
    local w3 = third.get("demo.nvim")
    ok(
      w3.path ~= nil,
      "a folder deleted behind git's back holds up no later run: " .. tostring(w3.err)
    )
    eq(third.drop_all(), {}, "the third run cleans up after itself")
    os.remove(left.path .. "/left-by-a-spec")
    eq(lib.remove_worktree(b, left.path), nil, "the first run's leftover goes once it is clean")
    git(b, { "worktree", "prune" })

    -- A run killed hard (2026-11-28: another session ended one with `taskkill /PID <pid> /T /F`) never reaches its own
    -- cleanup: the next run clears what a dead run left, and leaves a live run's folder and its own alone.
    local me = vim.uv.os_getpid()
    eq(lib.pid_alive(me), true, "this process is alive")
    local gone_proc = vim.system({ vim.v.progpath, "--version" }, { text = true })
    local gone_pid = gone_proc.pid
    gone_proc:wait(30000)
    ok(
      vim.wait(10000, function()
        return not lib.pid_alive(gone_pid)
      end, 50),
      "a process that has ended is not alive"
    )
    local root = vim.fs.joinpath(H.tmpdir(), ".run_all_tests-origin")
    local dead_base = vim.fs.joinpath(root, "999999991-100")
    local dead_pool = lib.worktree_pool({ ["demo.nvim"] = b }, dead_base)
    local dw = dead_pool.get("demo.nvim")
    ok(dw.path ~= nil, "the dead run's worktree: " .. tostring(dw.err))
    local dirty = lib.origin_worktree(b, "dirty.nvim", dead_base) or ""
    H.write(dirty .. "/left-by-a-spec", "x")
    vim.fn.mkdir(vim.fs.joinpath(dead_base, "empty.nvim"), "p") -- a removal that failed half way
    local live_base = vim.fs.joinpath(root, me .. "-100")
    local live = lib.origin_worktree(b, "live.nvim", live_base) or ""
    local own_base = vim.fs.joinpath(root, "999999992-200")
    vim.fn.mkdir(own_base, "p")
    local function alive(pid)
      return pid == me
    end
    local problems = lib.sweep_origin_runs(root, "999999992-200", alive)
    eq(#problems, 1, "one thing stays: " .. table.concat(problems, " | "))
    H.has(problems[1] or "", "dirty.nvim", "the worktree left dirty is named, not forced away")
    ok(vim.uv.fs_stat(dirty .. "/left-by-a-spec") ~= nil, "and what is in it stays")
    ok(vim.uv.fs_stat(dw.path or "") == nil, "the dead run's clean worktree is removed")
    ok(
      vim.uv.fs_stat(vim.fs.joinpath(dead_base, "empty.nvim")) == nil,
      "an empty folder of a half removal goes"
    )
    ok(vim.uv.fs_stat(live) ~= nil, "a live run's worktree is not touched")
    ok(vim.uv.fs_stat(own_base) ~= nil, "nor this run's own folder")
    os.remove(dirty .. "/left-by-a-spec")
    eq(lib.sweep_origin_runs(root, nil, alive), {}, "clean again, the rest goes")
    ok(vim.uv.fs_stat(dead_base) == nil, "and the dead run's folder with it")
    local listed = git(b, { "worktree", "list" })
    ok(
      not listed:find("999999991", 1, true),
      "git forgot every worktree of the dead run:\n" .. listed
    )
    eq(lib.remove_worktree(b, live), nil, "the live run's worktree goes when that run is done")
    eq(
      lib.sweep_origin_runs(vim.fs.joinpath(H.tmpdir(), "none"), nil, alive),
      {},
      "no folder: nothing to do"
    )

    local no_origin = H.tmpdir()
    git(no_origin, { "init", "-q", "-b", "main" })
    local none, why = lib.origin_worktree(no_origin, "x.nvim", base)
    ok(none == nil, "a checkout without a remote gets no worktree")
    ok(why ~= "", "and says why: " .. why)
  end

  -- the dependencies a repo's scripts/test.sh resolves, and the variable that hands one over
  eq(lib.env_name_of("testing.nvim"), "TESTING_NVIM_DIR", "testing.nvim -> $TESTING_NVIM_DIR")
  eq(lib.env_name_of("ui.nvim"), "UI_NVIM_DIR", "ui.nvim -> $UI_NVIM_DIR")
  local repo = H.tmpdir()
  H.write(
    repo .. "/scripts/test.sh",
    "#!/usr/bin/env bash\n# DEPS=('old.nvim')\nDEPS=('testing.nvim' 'lib.nvim' 'ui.nvim')\n"
  )
  eq(
    lib.test_deps(repo),
    { "testing.nvim", "lib.nvim", "ui.nvim" },
    "the DEPS line, in order (a comment does not count)"
  )
  eq(lib.test_deps(H.tmpdir()), {}, "no scripts/test.sh: no dependencies")

  -- the label a waiting session sees says how long a whole run normally takes
  H.has(lib.QUEUE_LABEL, "not hung", "the queue label says a long wait is normal")
  H.has(lib.QUEUE_LABEL, "min", "and how long")

  -- A repo run that outlasts its timeout, or dies hard: an INFRA row, and the caller (the whole run) goes on.
  local bash = lib.find_bash()
  local fake = H.tmpdir()
  local slash = function(s)
    return (s:gsub("\\", "/"))
  end
  local pidfile = slash(vim.fs.joinpath(H.tmpdir(), "editor.pid"))
  H.write(
    fake .. "/sleeper.lua",
    "local f = assert(io.open(arg[1], 'w')) f:write(tostring(vim.uv.os_getpid())) f:close() vim.uv.sleep(60000)\n"
  )
  -- the editor is a grandchild (bash -> test.sh -> nvim), as a real suite's is
  H.write(
    fake .. "/scripts/test.sh",
    '#!/usr/bin/env bash\n"$FAKE_NVIM" -n --clean --headless -u NONE -l sleeper.lua "$FAKE_PIDFILE"\n'
  )
  local started = vim.uv.hrtime()
  local slow = lib.run_testing(
    { name = "slow.nvim", dir = fake },
    bash,
    3000,
    { FAKE_NVIM = slash(vim.v.progpath), FAKE_PIDFILE = pidfile }
  )
  local took = (vim.uv.hrtime() - started) / 1e9
  eq(slow.kind, "infra", "a repo past its timeout is an INFRA row")
  H.has(slow.note, "timed out after 3 s", "that says it timed out")
  ok(took < 30, ("the run went on after the timeout, not after the editor (%.1f s)"):format(took))
  local editor_pid
  local pf = io.open(pidfile, "rb")
  if pf then
    editor_pid = tonumber(pf:read("*a"))
    pf:close()
  end
  ok(editor_pid ~= nil, "the fake suite started its editor")
  ok(
    vim.wait(10000, function()
      return not lib.pid_alive(editor_pid or 0)
    end, 50),
    "the timeout ended the grandchild editor too, not only test.sh"
  )

  H.write(fake .. "/scripts/test.sh", "#!/usr/bin/env bash\nkill -9 $$\n")
  local died = lib.run_testing({ name = "dies.nvim", dir = fake }, bash, 30000, nil)
  eq(died.kind, "infra", "a repo run that dies hard is an INFRA row: " .. died.note)
  ok(died.note ~= "", "with a note")
  ok(
    not died.note:find("timed out", 1, true),
    "a run that died is not reported as a timeout: " .. died.note
  )

  -- A run the timeout ends keeps what it had written, and is not green however green that looks. A run that has
  -- ended is judged even when a process it left behind holds the pipes. (The fake grandchildren end by themselves.)
  do
    local function suite(lines)
      H.write(
        fake .. "/scripts/test.sh",
        "#!/usr/bin/env bash\n" .. table.concat(lines, "\n") .. "\n"
      )
    end
    local green_ir = [[printf '%s' '{"summary":{"pass":3}}' > "$2"]]
    local function printed(row)
      return table.concat(lib.timeout_output(row), "\n")
    end

    suite({ green_ir, "echo ALL GREEN", "echo last-on-stderr >&2", "sleep 8" })
    local late = lib.run_testing({ name = "late.nvim", dir = fake }, bash, 3000, nil)
    eq(late.kind, "infra", "a run past its timeout is not green, whatever it had written")
    H.has(late.note, "timed out after 3 s", "it says it timed out")
    H.has(printed(late), "ALL GREEN", "what it had written to stdout is printed")
    H.has(printed(late), "last-on-stderr", "and to stderr")

    suite({ "seq 1 100", "sleep 8" })
    local long = lib.run_testing({ name = "long.nvim", dir = fake }, bash, 3000, nil)
    H.has(printed(long), "the last 40 of 100 lines", "a long output is cut to its end")
    H.has(printed(long), "\n  100", "which holds the last line")
    ok(not printed(long):find("\n  60\n", 1, true), "and not what came before")

    local marker = slash(vim.fs.joinpath(H.tmpdir(), "grandchild-done"))
    suite({ green_ir, "echo done", "( sleep 7; echo x > '" .. marker .. "' ) &", "exit 0" })
    local held = lib.run_testing({ name = "held.nvim", dir = fake }, bash, 6000, nil)
    eq(held.kind, "ok", "the run's own result, not a timeout: " .. held.note)
    H.has(held.note, "may be incomplete", "with a note that the output may not be all of it")
    ok(
      held.secs < 6,
      ("after the grace period, not after the grandchild (%.1f s)"):format(held.secs)
    )
    eq(printed(held), "", "nothing is printed for a run that ended in time")
    ok(
      vim.wait(20000, function()
        return vim.uv.fs_stat(marker) ~= nil
      end, 50),
      "the process it left behind was not killed"
    )

    suite({ "echo early >&2", "( sleep 0.5; echo LATE-LINE >&2 ) &", "exit 2" })
    local tail = lib.run_testing({ name = "tail.nvim", dir = fake }, bash, 30000, nil)
    H.has(tail.note, "LATE-LINE", "output that follows the exit within the grace period is read")
    ok(not tail.note:find("incomplete", 1, true), "and is then complete: " .. tail.note)

    local own = H.tmpdir()
    H.write(
      own .. "/TESTS/run.lua",
      "io.stdout:write('LIB_TESTS_OK\\n') io.stdout:flush() vim.uv.sleep(8000)\n"
    )
    local row = lib.run_own({ name = "own.nvim", dir = own }, "LIB_TESTS_OK", 3000, bash)
    eq(row.kind, "infra", "the sentinel of a run that timed out does not count")
    H.has(row.note, "timed out", "it says it timed out")
    H.has(printed(row), "LIB_TESTS_OK", "and what it had written is printed")
  end

  -- A red repo keeps its IR (the messages of its red cases) in keep_dir; a green one keeps nothing.
  local keep = vim.fs.joinpath(H.tmpdir(), "kept")
  local red_ir = '{"summary":{"pass":1,"error":1},"cases":[{"id":"TESTS/a_spec.lua::x","status":"error",'
    .. '"message":"boom under load"}]}'
  H.write(
    fake .. "/scripts/test.sh",
    "#!/usr/bin/env bash\nprintf '%s' '" .. red_ir .. '\' > "$2"\nexit 1\n'
  )
  local red = lib.run_testing({ name = "red.nvim", dir = fake }, bash, 30000, nil, keep)
  eq(red.kind, "red", "a red IR with exit 1 is a red row: " .. red.note)
  ok(red.ir ~= nil, "the red row names where its IR was kept")
  local kept = red.ir and io.open(red.ir, "rb")
  local kept_raw = kept and kept:read("*a") or ""
  if kept then
    kept:close()
  end
  H.has(kept_raw, "boom under load", "the kept IR holds the red case's message")
  local no_keep = lib.run_testing({ name = "red2.nvim", dir = fake }, bash, 30000, nil)
  eq(no_keep.ir, nil, "without keep_dir no IR is kept")
  H.write(
    fake .. "/scripts/test.sh",
    '#!/usr/bin/env bash\nprintf \'%s\' \'{"summary":{"pass":3}}\' > "$2"\nexit 0\n'
  )
  local green = lib.run_testing({ name = "green.nvim", dir = fake }, bash, 30000, nil, keep)
  eq(green.kind, "ok", "a green IR with exit 0 is a green row: " .. green.note)
  eq(green.ir, nil, "a green row keeps no IR")
  ok(
    vim.uv.fs_stat(vim.fs.joinpath(keep, "green.nvim.json")) == nil,
    "and nothing is written for it"
  )

  -- the queue: one slot for the whole run
  local found = vim.api.nvim_get_runtime_file("lua/testing/queue.lua", false)[1]
  local testing_dir = found and vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(found)))
  -- not ipairs: an unset $TESTING_NVIM_DIR is a nil in the list and would end it before $REPOS_DIR
  local candidates = {
    vim.env.TESTING_NVIM_DIR or "",
    vim.env.REPOS_DIR and (vim.env.REPOS_DIR .. "/testing.nvim") or "",
  }
  for i = 1, #candidates do
    local dir = candidates[i]
    if not testing_dir and dir ~= "" and vim.uv.fs_stat(dir .. "/lua/testing/queue.lua") then
      testing_dir = dir
    end
  end
  if not testing_dir then
    print(
      "n/a  testing.nvim not found (runtimepath, $TESTING_NVIM_DIR, $REPOS_DIR): the queue is not checked"
    )
    return
  end
  local lock = vim.fs.joinpath(H.tmpdir(), "heavy.lock")
  -- the suite runs with the queue switched off for its specs (and maybe inside a holder's token): a fresh queue here
  local saved_env = {}
  for _, name in ipairs({
    "TESTING_QUEUE",
    "TESTING_HEAVY_RUN",
    "TESTING_QUEUE_FILE",
    "TESTING_QUEUE_SLOTS",
    "CI",
  }) do
    saved_env[name] = vim.env[name]
    vim.env[name] = nil
  end
  vim.env.TESTING_QUEUE_FILE = lock
  -- a module of its own: the runner's copy may hold the real queue, and a nested acquire would only count up
  local runners_queue = package.loaded["testing.queue"]
  package.loaded["testing.queue"] = nil
  local said = {}
  local okc, queue, handle = pcall(lib.take_queue, testing_dir, function(s)
    said[#said + 1] = s
  end)
  local held_lock = vim.uv.fs_stat(lock) ~= nil
  local token = vim.env.TESTING_HEAVY_RUN
  local child = okc
      and vim
        .system({ vim.v.progpath, "-n", "--clean", "--headless", "-u", "NONE", "-l", "-" }, {
          stdin = "io.stdout:write(os.getenv('TESTING_HEAVY_RUN') or '')",
          text = true,
        })
        :wait(30000)
    or {}
  if okc and queue then
    queue.release(handle)
  end
  local lock_after = vim.uv.fs_stat(lock) ~= nil
  package.loaded["testing.queue"] = runners_queue
  for name, value in pairs(saved_env) do
    vim.env[name] = value
  end
  vim.env.TESTING_QUEUE_FILE = saved_env.TESTING_QUEUE_FILE

  ok(okc, "take_queue does not throw: " .. tostring(queue))
  ok(
    queue ~= nil and handle ~= nil,
    "testing.nvim found: the run takes the queue (" .. table.concat(said) .. ")"
  )
  ok(held_lock, "the lock file of the queue is held while the repos run")
  ok(token ~= nil and token ~= "", "the holder's token is in $TESTING_HEAVY_RUN")
  eq(
    child.stdout,
    token,
    "a repo run started by the script inherits the token, so it never waits for the slot"
  )
  ok(not lock_after, "the slot is given back at the end")

  -- the script for real (one repo, an empty folder: nothing is run), on a lock file of its own so that it never waits
  -- for this machine's queue: it must take the queue, not fall back to "every repo queues on its own"
  local empty_repos = H.tmpdir()
  vim.fn.mkdir(vim.fs.joinpath(empty_repos, "replacer.nvim"), "p")
  local lib_dir = vim.api
    .nvim_get_runtime_file("lua/lib/nvim", false)[1]
    :gsub("[/\\]lua[/\\]lib[/\\]nvim[/\\]?$", "")
  local real = vim
    .system({
      vim.v.progpath,
      "-n",
      "--clean",
      "--headless",
      "-u",
      "NONE",
      "-l",
      script,
      "--only=replacer.nvim",
    }, {
      text = true,
      cwd = vim.fn.getcwd(),
      env = {
        TESTING_QUEUE = "",
        TESTING_HEAVY_RUN = "",
        TESTING_QUEUE_FILE = vim.fs.joinpath(H.tmpdir(), "real.lock"),
        TESTING_NVIM_DIR = testing_dir,
        NVIM_CONFIG_DIR = vim.fn.getcwd(),
        REPOS_DIR = empty_repos,
        LIB_NVIM_DIR = lib_dir,
        NVIM = "",
        NVIM_LISTEN_ADDRESS = "",
      },
    })
    :wait(120000)
  local real_out = (real.stdout or "") .. (real.stderr or "")
  ok(
    not real_out:find("cannot load testing.queue", 1, true)
      and not real_out:find("testing.nvim not found", 1, true),
    "the real script loads testing.queue (lib.nvim is on its runtimepath first):\n" .. real_out
  )
  -- replacer.nvim was listed as a repo without specs long after it had some: every run passed over them in silence
  H.has(real_out, "no runner (no scripts/test.sh)", "replacer.nvim is judged like every other repo")

  local none_said = {}
  local q2, h2 = lib.take_queue(vim.fs.joinpath(H.tmpdir(), "no-testing"), function(s)
    none_said[#none_said + 1] = s
  end)
  ok(q2 == nil and h2 == nil, "without testing.nvim the run goes on without the queue")
  H.has(table.concat(none_said), "testing.nvim not found", "and says so")
end
