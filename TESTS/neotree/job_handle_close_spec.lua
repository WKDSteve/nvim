-- TESTS/neotree/job_handle_close_spec.lua -- config/neotree/job_handle_close.lua: neo-tree's
-- `utils.job` spawned git with vim.uv.spawn and never closed the uv_process_t, so every
-- git status/rev-parse/ls-files left one inactive process handle in the loop for good
-- (984 after an 11-h session). The patch must close the handle once the job is finished,
-- still hand the caller's callback the same arguments, return the job unchanged, and
-- install only once.
--
-- The spec counts and closes only the handles of its own jobs, never every process handle of the loop: under
-- testing.nvim it runs in the runner's editor, where the child that runs another spec file is a process handle too
-- (closed here, the runner never learned the child's exit code and waited for its file limit).

return function(H)
  local eq, ok = H.eq, H.ok
  local uv = vim.uv or vim.loop
  local patch = require("config.neotree.job_handle_close")

  -- The process handles of the jobs this spec started.
  local own = {}

  ---@param job table|nil
  ---@return table|nil job
  local function track(job)
    if job and job.handle then
      own[#own + 1] = job.handle
    end
    return job
  end

  -- Own process handles that are not closing: what accumulated in the real session.
  local function open_processes()
    local n = 0
    for _, h in ipairs(own) do
      if not h:is_closing() then
        n = n + 1
      end
    end
    return n
  end

  local function settle()
    -- Let pending close callbacks run.
    vim.wait(50, function()
      return false
    end)
  end

  local nvim = vim.v.progpath
  local CMD = { nvim, "--clean", "--headless", "-es", "+lua io.stdout:write('hi')", "+qa!" }

  -- Fake utils.job with the upstream shape: spawn, collect stdout, call on_exit, never close.
  local function fake_job(cmd, opts, on_exit)
    local out = {}
    local stdout = assert(uv.new_pipe(false))
    local exited, closed, code = false, false, nil
    local function finish()
      if exited and closed and on_exit then
        on_exit(code, out, {})
      end
    end
    local spawnopts = opts or {}
    spawnopts.args = { unpack(cmd, 2) }
    spawnopts.stdio = { nil, stdout, nil }
    local handle, pid = uv.spawn(cmd[1], spawnopts, function(c)
      code, exited = c, true
      finish()
    end)
    stdout:read_start(function(_, data)
      if data then
        out[#out + 1] = data
      else
        stdout:close()
        closed = true
        finish()
      end
    end)
    return { handle = handle, pid = pid }, pid
  end

  local function run(job_fn, n)
    local results = {}
    for i = 1, n do
      local job = track(job_fn(CMD, nil, function(code, stdout)
        results[i] = { code = code, out = table.concat(stdout) }
      end))
      ok(job and job.handle, "the job comes back with its handle")
    end
    ok(
      vim.wait(20000, function()
        return #results == n
      end),
      "all jobs finished"
    )
    settle()
    return results
  end

  -- A process handle somebody else has open while the spec runs, as the runner's child editor is.
  local foreign_stdin = assert(uv.new_pipe(false))
  local foreign = assert(
    uv.spawn(
      nvim,
      { args = { "--clean", "--headless", "-es" }, stdio = { foreign_stdin, nil, nil } },
      function() end
    )
  )

  -- The bug, shown on the unpatched shape: every finished job leaves its handle open.
  run(fake_job, 3)
  eq(open_processes(), 3, "unpatched: three finished jobs leave three open handles")
  for _, h in ipairs(own) do
    if not h:is_closing() then
      h:close()
    end
  end
  settle()
  eq(open_processes(), 0, "the handles of the unpatched jobs are closed")

  local fake = { job = fake_job }
  ok(patch.install(fake), "install on a utils table succeeds")
  local wrapped = fake.job
  ok(patch.install(fake), "a second install reports success")
  ok(fake.job == wrapped, "a second install does not wrap twice")

  local results = run(fake.job, 3)
  eq(open_processes(), 0, "patched: no handle stays open after the jobs finished")
  for i = 1, 3 do
    eq(results[i], { code = 0, out = "hi" }, "patched: callback " .. i .. " gets code and stdout")
  end

  -- No callback is allowed (upstream's on_exit is optional); the handle still closes.
  local silent = track(fake.job(CMD, nil, nil))
  ok(silent and silent.handle, "a job without callback comes back with its handle")
  ok(
    vim.wait(20000, function()
      settle()
      return open_processes() == 0
    end),
    "patched: a job without callback closes its handle too"
  )

  ok(not patch.install({}), "a table without job is not patched")

  -- The real module, when lazy.nvim has it.
  local data = vim.fn.stdpath("data") .. "/lazy/neo-tree.nvim"
  if vim.fn.isdirectory(data) == 1 then
    vim.opt.rtp:prepend(data)
    local loaded, utils = pcall(require, "neo-tree.utils")
    if loaded and type(utils.job) == "function" then
      ok(patch.install(utils), "install on the real neo-tree.utils")
      local real = run(utils.job, 3)
      eq(open_processes(), 0, "real neo-tree: no handle stays open after the jobs finished")
      eq(real[1], { code = 0, out = "hi" }, "real neo-tree: callback gets code and stdout")
    end
  end

  ok(not foreign:is_closing(), "a process handle of somebody else is left alone")
  foreign_stdin:close() -- the end of its input ends the child
  foreign:kill("sigterm")
  foreign:close()
end
