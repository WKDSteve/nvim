---@module 'bindings.usrcmds.plugin_repos.runner'
---@brief `:MyPlugins runner start|stop|status [repo]`, `runner autostart on|off|status` - the GitHub Actions self-hosted runner of a private repo.
---@description
--- The private repos (casedesk.nvim, my.nvim, tasks.nvim, rules.nvim, tasks-vault, rules-vault, appkit, tasks-desktop,
--- rules-desktop, ai-desktop, docmap-desktop) have no paid GitHub
--- plan, so their CI runs on a self-hosted runner on this machine instead of GitHub-hosted minutes (tasks-vault/TOOLS/self-hosted-runner.md has the one-time setup).
--- The public apps (hub-desktop, testing-desktop, pult, streamtap, casedesk-web, tasks-mobile) have a runner here
--- too, for the jobs their workflows send to this machine.
--- The runner is a long-lived process (`run.cmd` in its own directory under
--- `%USERPROFILE%\actions-runners\<repo>`) that listens for jobs; nothing starts it automatically, so a push stays
--- "Queued" (discarded after 24h, no red mark) until someone starts it. A repo may have further instances
--- (`<repo>+<n>`, jobs of one run in parallel; same rules as `scripts/runner_names.ps1`): a repo name stands for
--- all its folders, `<repo>+<n>` for that one.
---
---  - `runner start [repo]`    launch run.cmd of each runner folder (or of all) in a terminal.nvim split
---                             `runner-<folder>`; a no-op for a split that is already running
---  - `runner stop [repo]`     stop the terminals' jobs (kills run.cmd and the Runner.Listener.exe it spawned)
---  - `runner status [repo]`   ask GitHub whether each runner is online/offline/busy (`gh api`), a line per folder
---
---  - `runner autostart on|off|status`  a scheduled task "GitHub Runners" of this user that runs
---                             `scripts/runners.ps1 ensure all` at every logon and every hour (a runner that died
---                             comes back; with all running it changes nothing, windowless, runs never overlap; no
---                             elevated shell needed on most machines); `off` removes it, `status` lists the triggers
---
--- On the workstation (`lua/machine_guard.lua`) `start` and `autostart on` refuse: a runner takes CI jobs that
--- build and start the native apps, and the logon task is a hidden PowerShell, both what the EDR reports there.
--- `stop`, `status` and `autostart off|status` stay allowed.
---
--- This is the GitHub-registered runner SERVICE, not local CI: `testing ci` / `:Testing ci` (testing.nvim) runs a
--- repo's pipeline on this machine without going through GitHub Actions at all -- the two are independent.
---
--- No "install as a Windows service" here on purpose: that needs an elevated shell
--- (`setup-runner.ps1 -Service`, see the doc) and is a one-time, manual, admin-rights step, not something a
--- usercmd should do on an ordinary Neovim session.

local notify = require("lib.nvim.notify").create("[usrcmds.plugin_repos.runner]")
local workstation = require("machine_guard")

local M = {}

local uv = vim.uv or vim.loop

---The repos with a registered self-hosted GitHub Actions runner.
M.REPOS = {
  "casedesk.nvim",
  "my.nvim",
  "tasks.nvim",
  "rules.nvim",
  "tasks-vault",
  "rules-vault",
  "appkit",
  "tasks-desktop",
  "rules-desktop",
  "ai-desktop",
  "docmap-desktop",
  "hub-desktop",
  "testing-desktop",
  "pult",
  "streamtap",
  "casedesk-web",
  "tasks-mobile",
}

---Name of the scheduled task that starts the runners at logon (`runner autostart on`).
M.AUTOSTART_TASK = "GitHub Runners"

---@param name string
---@return boolean
function M.is_known(name)
  return vim.tbl_contains(M.REPOS, name)
end

---Whether `name` is a runner folder of a known repo: `<repo>` or a further instance `<repo>+<n>`.
---@param name string
---@return boolean
function M.is_known_instance(name)
  return M.is_known(name) or (name:match("%+%d+$") ~= nil and M.is_known(M.instance_repo(name)))
end

---`%USERPROFILE%\actions-runners`, forward slashes: the folder that holds every runner folder.
---@return string
function M.runners_root()
  return (vim.env.USERPROFILE or ""):gsub("\\", "/") .. "/actions-runners"
end

---`%USERPROFILE%\actions-runners\<name>`, forward slashes. `name` is a runner folder: `<repo>` or `<repo>+<n>`.
---@param name string
---@return string
function M.runner_dir(name)
  return M.runners_root() .. "/" .. name
end

-- Runner instances. Twin of scripts/runner_names.ps1 (the two cannot share code, PowerShell vs Lua, so a change goes
-- into both): one runner of a repository lives in <root>/<repo>, a further instance of the same repository in
-- <root>/<repo>+<n>, registered on GitHub as <COMPUTERNAME>-<repo>-<n>
-- (tasks-vault/TOOLS/scripts/self-hosted-runner/setup-runner.ps1 -Instance <n>).

---The repository a runner folder serves: the name without a trailing `+<n>` (`Get-RunnerRepo`).
---@param folder string
---@return string
function M.instance_repo(folder)
  return (folder:gsub("%+%d+$", ""))
end

---The end of the runner's name on GitHub: `-<repo>` for the first instance, `-<repo>-<n>` for a further one
---(`Get-RunnerRemoteSuffix`).
---@param folder string
---@return string
function M.remote_suffix(folder)
  local repo, n = folder:match("^(.+)%+(%d+)$")
  if repo then
    return ("-%s-%s"):format(repo, n)
  end
  return "-" .. folder
end

---The instance number of a runner folder: 1 for `<repo>`, n for `<repo>+<n>`.
---@param folder string
---@return integer
local function instance_number(folder)
  return tonumber(folder:match("%+(%d+)$")) or 1
end

---The runner folders a name stands for (`Expand-RunnerFolder` for one name): a repository name is that folder and
---each further instance of it (`<repo>+<n>`, not a longer name that only starts like it), the first instance
---first, then by number; a folder name with `+<n>` is just that one. With no folder on disk the name stays alone,
---so a caller can still report it as not installed.
---@param name string
---@param root? string Default `M.runners_root()`
---@return string[]
function M.instances(name, root)
  if name:match("%+%d+$") then
    return { name }
  end
  local found = {}
  local handle = uv.fs_scandir(root or M.runners_root())
  while handle do
    local entry, kind = uv.fs_scandir_next(handle)
    if not entry then
      break
    end
    local mine = entry == name or entry:match("^" .. vim.pesc(name) .. "%+%d+$") ~= nil
    if mine and (kind == nil or kind == "directory") then
      found[#found + 1] = entry
    end
  end
  if #found == 0 then
    return { name }
  end
  table.sort(found, function(a, b)
    return instance_number(a) < instance_number(b)
  end)
  return found
end

---The runner folders of one repo or instance (or of every repo in `M.REPOS`), in that order.
---@param repo? string
---@return string[]
function M.all_instances(repo)
  local out = {}
  for _, name in ipairs(repo and { repo } or M.REPOS) do
    vim.list_extend(out, M.instances(name))
  end
  return out
end

---Full "owner/repo" for `gh api`, resolved from the actual plugin spec rather than a hardcoded owner (falls
---back to this author's own account when the spec lookup fails, e.g. plugins.personal not loadable here).
---@param name string
---@return string
local function owner_repo(name)
  local ok, list = pcall(require, "plugins.personal.core.list")
  if ok then
    local entries = list.read()
    if entries then
      for _, e in ipairs(entries) do
        if e.name == name then
          return e.repo
        end
      end
    end
  end
  return "WKDSteve/" .. name
end

---Name of the terminal that shows a runner's listener output.
---@param name string
---@return string
function M.terminal_name(name)
  return "runner-" .. name
end

---Lua pattern of the dependency-checkout overrides (`LIB_NVIM_DIR=<local checkout>`, ...) that `scripts/test.sh`
---lets win over `.deps/`. Twin of the regex in `scripts/runners.ps1` (`^[A-Z0-9_]+_NVIM_DIR$`); the two cannot
---share code (PowerShell vs Lua), so a change goes into both. Known gaps, harmless today: no `.nvim` suffix
---(`SNACKS_DIR`, `NVIM_TREE_LUA_DIR`) and the old spelling `LIB_NVIM_PATH`.
M.OVERRIDE_PATTERN = "^[A-Z0-9_]+_NVIM_DIR$"

---The names in `environ` that are dependency overrides. Windows environment names are case-insensitive, so they
---are matched upper-cased there (the returned names keep their spelling, they are what `os_unsetenv` needs).
---@param environ table<string, string> Like `vim.fn.environ()`.
---@param case_insensitive? boolean Default: true on Windows.
---@return string[] names Sorted.
function M.override_names(environ, case_insensitive)
  if case_insensitive == nil then
    case_insensitive = require("lib.nvim.cross.platform.is_windows")()
  end
  local names = {}
  for name in pairs(environ) do
    local key = case_insensitive and name:upper() or name
    if key:match(M.OVERRIDE_PATTERN) then
      names[#names + 1] = name
    end
  end
  table.sort(names)
  return names
end

---Run `fn` with the dependency overrides taken out of THIS editor's environment, then put them back (also when
---`fn` throws). A runner started from the editor is a child of it and would inherit `LIB_NVIM_DIR`, so CI would
---test the working tree instead of ci-verified (same bug as `scripts/runners.ps1`, fixed there in e4b3147).
---`term.run` can only ADD to a child's environment (`env`), never remove, hence the in-process removal; it is
---safe because the native backend spawns the job synchronously inside `term.run`.
---@param fn fun(): ...
---@return any ... Whatever `fn` returned.
function M.without_overrides(fn)
  local saved = {}
  for _, name in ipairs(M.override_names(vim.fn.environ())) do
    saved[name] = vim.uv.os_getenv(name)
    vim.uv.os_unsetenv(name)
  end
  local res = vim.F.pack_len(pcall(fn))
  for name, value in pairs(saved) do
    vim.uv.os_setenv(name, value)
  end
  if not res[1] then
    error(res[2], 0)
  end
  return unpack(res, 2, res.n)
end

---terminal.nvim, when it can run a listener (same contract the former `ci.lua` used, minus the backend check: a runner's
---output is not time-critical the way a CI job's completion report is, so tmux/WezTerm are fine here too).
---`M._terminal` is a seam for specs (a fake with `names`/`run`).
---@return table|nil term
---@return string|nil why
local function terminal_module()
  if M._terminal then
    return M._terminal, nil
  end
  local ok, term = pcall(require, "terminal")
  if not ok or type(term) ~= "table" or type(term.run) ~= "function" then
    return nil, "terminal.nvim is not available"
  end
  local got, status = pcall(term.status)
  if not got or type(status) ~= "table" or not status.ready then
    return nil, "terminal.nvim is not set up"
  end
  return term, nil
end

---Start one runner's run.cmd in a terminal.nvim split. A no-op (warns) when that split is already running --
---run.cmd refuses a second instance of the same runner anyway, and a stray extra terminal would just confuse
---`stop`'s one-name-per-runner assumption.
---@param name string
local function start_one(name)
  local dir = M.runner_dir(name)
  if not uv.fs_stat(dir .. "/run.cmd") then
    notify.error(
      ("%s: no runner installed at %s (see tasks-vault/TOOLS/self-hosted-runner.md)"):format(
        name,
        dir
      )
    )
    return
  end
  local term, why = terminal_module()
  if not term then
    notify.error(("%s: cannot start without terminal.nvim (%s)"):format(name, why))
    return
  end
  if vim.tbl_contains(term.names(true), M.terminal_name(name)) then
    notify.warn(("%s: already running (terminal %s)"):format(name, M.terminal_name(name)))
    return
  end
  local ok, started, err = pcall(M.without_overrides, function()
    return term.run({ dir .. "/run.cmd" }, {
      name = M.terminal_name(name),
      direct = true,
      cwd = dir,
      layout = "split",
      focus = false,
      start_insert = false,
      close = "never",
      session = false,
    })
  end)
  if not ok or not started then
    notify.error(("%s: cannot start: %s"):format(name, tostring(ok and err or started)))
    return
  end
  notify.info(("%s: runner starting (terminal %s)"):format(name, M.terminal_name(name)))
end

---Start one runner (or all of them).
---@param repo? string
function M.start(repo)
  -- a runner takes the CI jobs that build and start the native apps: not on the workstation (EDR)
  if workstation.refused(":MyPlugins runner start") then
    return
  end
  for _, name in ipairs(M.all_instances(repo)) do
    start_one(name)
  end
end

---Stop the terminal jobs of one repo's runner folders (or of all). A no-op (info, not a warning: "already stopped" is the
---common, expected case) when it is not running.
---@param repo? string
function M.stop(repo)
  local term, why = terminal_module()
  if not term then
    notify.error("cannot stop without terminal.nvim (" .. why .. ")")
    return
  end
  for _, name in ipairs(M.all_instances(repo)) do
    if not vim.tbl_contains(term.names(true), M.terminal_name(name)) then
      notify.info(("%s: not running"):format(name))
    else
      local ok, err = term.close({ name = M.terminal_name(name) })
      if ok then
        notify.info(("%s: runner stopped"):format(name))
      else
        notify.error(("%s: could not stop: %s"):format(name, tostring(err)))
      end
    end
  end
end

---How long one `gh api` call of `runner status` may take before it is killed (ms).
M.STATUS_TIMEOUT_MS = 20000

---The runner folder as the first column of a status line (`tasks-desktop+2` is 15 characters).
---@param name string
---@return string
local function label(name)
  return ("%-16s"):format(name)
end

---The runner of one folder among the runners GitHub lists for its repository: the one whose name ends in
---`remote_suffix(folder)` (`<COMPUTERNAME>-<repo>` or `<COMPUTERNAME>-<repo>-<n>`; case does not count), like
---`ConvertTo-Remote` in runners.ps1. `-tasks-desktop` does not take `PC-tasks-desktop-2`.
---@param folder string
---@param runners table[]
---@return table|nil
function M.find_runner(folder, runners)
  local suffix = M.remote_suffix(folder):lower()
  for _, r in ipairs(runners) do
    local name = type(r) == "table" and type(r.name) == "string" and r.name:lower() or ""
    if #name >= #suffix and name:sub(-#suffix) == suffix then
      return r
    end
  end
  return nil
end

---The status line of one runner folder from the result of its repository's `gh api` call, and whether it needs
---attention.
---@param name string Runner folder: `<repo>` or `<repo>+<n>`
---@param res { code: integer, signal?: integer, stdout?: string, stderr?: string }
---@return string line, boolean offline
function M.status_line(name, res)
  if res.code ~= 0 then
    local why = vim.trim(res.stderr or "")
    -- vim.system kills a call that outlives its `timeout` and reports exit code 124
    if why == "" and (res.code == 124 or (res.signal or 0) ~= 0) then
      why = ("no answer within %d s"):format(M.STATUS_TIMEOUT_MS / 1000)
    end
    return label(name) .. " gh api failed: " .. why, true
  end
  local ok, doc = pcall(vim.json.decode, res.stdout or "")
  local list = ok and type(doc) == "table" and type(doc.runners) == "table" and doc.runners or {}
  local runner = M.find_runner(name, list)
  if not runner then
    return label(name) .. " no runner registered", true
  end
  local state = runner.busy and (tostring(runner.status) .. ", busy") or tostring(runner.status)
  return label(name) .. " " .. state, runner.status ~= "online"
end

---Ask GitHub whether the runners of one repo (or of all) are online, and whether they are busy: a line for each
---runner folder (`tasks-desktop`, `tasks-desktop+2`). One `gh api` call per repository, also when it has several
---folders; the calls run at the same time and never block the editor (each one is killed after
---`STATUS_TIMEOUT_MS`); one message at the end lists the runners in the order of `M.REPOS`, instances by number.
---@param repo? string A repo, or one runner folder `<repo>+<n>`
function M.status(repo)
  local repos = repo and { M.instance_repo(repo) } or M.REPOS
  local folders = {}
  for i, name in ipairs(repos) do
    folders[i] = repo and M.instances(repo) or M.instances(name)
  end
  local lines, any_offline, pending = {}, false, #repos
  local function done(i, got, offline)
    lines[i] = got
    any_offline = any_offline or offline
    pending = pending - 1
    if pending > 0 then
      return
    end
    local all = {}
    for _, got_lines in ipairs(lines) do
      vim.list_extend(all, got_lines)
    end
    local text = table.concat(all, "\n")
    if any_offline then
      notify.warn(text)
    else
      notify.info(text)
    end
  end
  for i, name in ipairs(repos) do
    local function answer(res)
      local got, offline = {}, false
      for _, folder in ipairs(folders[i]) do
        local line, off = M.status_line(folder, res)
        got[#got + 1] = line
        offline = offline or off
      end
      done(i, got, offline)
    end
    local argv = { "gh", "api", ("repos/%s/actions/runners"):format(owner_repo(name)) }
    local opts = { text = true, timeout = M.STATUS_TIMEOUT_MS }
    local started, err = pcall(vim.system, argv, opts, function(res)
      vim.schedule(function()
        answer(res)
      end)
    end)
    if not started then
      answer({ code = 1, stderr = tostring(err) })
    end
  end
end

---How often the task runs `runners.ps1 ensure all` besides the logon (hours).
M.AUTOSTART_EVERY_HOURS = 1

---PowerShell that registers the task: two triggers (at logon, then every `AUTOSTART_EVERY_HOURS` hours), the
---logon one so that a reboot brings the runners back, the repeating one so that a runner that died comes back on its
---own. `conhost --headless` runs it without a console window (a hidden PowerShell would flash one every hour), a
---second run never overlaps the first (`IgnoreNew`). Runs as the current user, not as a service: a service runs as
---another account without this user's PATH (scoop shims, cargo, ...) and needs an elevated shell.
---@param task string Name of the scheduled task
---@param script string Windows path of runners.ps1
---@return string
function M.autostart_script(task, script)
  return table.concat({
    "$ErrorActionPreference = 'Stop'",
    ("$run = '--headless pwsh -NoProfile -File \"%s\" ensure all'"):format(script),
    "$action = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument $run",
    "$logon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME",
    ("$hourly = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Hours %d) -RepetitionDuration (New-TimeSpan -Days 3650)"):format(
      M.AUTOSTART_EVERY_HOURS
    ),
    "$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -Hidden -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 30)",
    ("Register-ScheduledTask -TaskName '%s' -Action $action -Trigger $logon,$hourly -Settings $settings -Force | Out-Null"):format(
      task
    ),
    ("'registered: %s (at logon, every %d h)'"):format(task, M.AUTOSTART_EVERY_HOURS),
  }, "\n")
end

---PowerShell that lists the triggers of the task (fails when there is no such task).
---@param task string
---@return string
function M.autostart_status_script(task)
  return table.concat({
    "$ErrorActionPreference = 'Stop'",
    ("$t = Get-ScheduledTask -TaskName '%s'"):format(task),
    "$t.Triggers | ForEach-Object { 'trigger: ' + $_.CimClass.CimClassName + $(if ($_.Repetition.Interval) { ' every ' + $_.Repetition.Interval } else { '' }) }",
    "'overlap: ' + $t.Settings.MultipleInstances",
    "'state: ' + $t.State",
  }, "\n")
end

---argv of `pwsh -Command <script>` for a script: the script is one argument in plain text. Not `-EncodedCommand`:
---a base64 command line is what an EDR (CrowdStrike Falcon on the workstation) reads as an obfuscated attack, and
---`autostart status` runs there. The quoting is libuv's (vim.system), which PowerShell's own argument parser undoes;
---a terminating error (`$ErrorActionPreference = 'Stop'`) ends `-Command` with exit code 1, as it did before.
---@param code string
---@return string[]
function M.pwsh_argv(code)
  local shell = vim.fn.executable("pwsh") == 1 and "pwsh" or "powershell"
  -- without it the progress records of the ScheduledTasks cmdlets reach stderr as `#< CLIXML` and end up
  -- in the notification next to the real answer
  code = "$ProgressPreference = 'SilentlyContinue'\n" .. code
  return { shell, "-NoProfile", "-NonInteractive", "-Command", code }
end
local pwsh_argv = M.pwsh_argv

---The call for `runner autostart on|off|status`: a scheduled task of the current user that runs
---`runners.ps1 ensure all` at logon and every hour (see `autostart_script`). Returns the argv, or nil and why.
---@param action "on"|"off"|"status"
---@return string[]|nil argv
---@return string|nil err
function M.autostart_argv(action)
  local task = M.AUTOSTART_TASK
  if action == "off" then
    return { "schtasks", "/Delete", "/TN", task, "/F" }
  elseif action == "status" then
    return pwsh_argv(M.autostart_status_script(task))
  elseif action == "on" then
    local path = vim.fs.normalize(vim.fn.stdpath("config") .. "/scripts/runners.ps1")
    local script = path:gsub("/", "\\")
    if script:find("[\"']") then
      return nil, "the path of runners.ps1 has a quote (" .. script .. "): create the task by hand"
    end
    return pwsh_argv(M.autostart_script(task, script))
  end
  return nil, "unknown action '" .. tostring(action) .. "' (on, off, status)"
end

---Switch the start at logon on or off, or say whether it is set up.
---@param action "on"|"off"|"status"
function M.autostart(action)
  -- `on` registers a hidden PowerShell that starts the runners at every logon: not on the workstation
  -- (EDR); `off` and `status` only remove or read the task
  if action == "on" and workstation.refused(":MyPlugins runner autostart on") then
    return
  end
  local argv, why = M.autostart_argv(action)
  if not argv then
    notify.error(why or "autostart: nothing to do")
    return
  end
  -- asynchronous: starting PowerShell alone takes a second or more, the editor must not wait for it
  local started, err = pcall(vim.system, argv, { text = true }, function(res)
    vim.schedule(function()
      local text = vim.trim((res.stdout or "") .. (res.stderr or ""))
      if res.code == 0 then
        notify.info(("autostart %s: %s"):format(action, text ~= "" and text or "ok"))
      elseif action == "status" then
        notify.warn(
          ("autostart: no scheduled task '%s' (`:MyPlugins runner autostart on` creates it)"):format(
            M.AUTOSTART_TASK
          )
        )
      else
        notify.error(("autostart %s failed (exit %d): %s"):format(action, res.code, text))
      end
    end)
  end)
  if not started then
    notify.error(("autostart %s: cannot start PowerShell: %s"):format(action, tostring(err)))
  end
end

---The argument type of the repo name (the private repos with a self-hosted runner).
function M.register_types()
  require("lib.nvim.bindings.usercmd.composer").register_type("MYPLUGINS_RUNNER_REPO", {
    desc = "A private repo with a self-hosted GitHub Actions runner or one of its further runner folders <repo>+<n> (<Tab> lists the repos)",
    validate = function(raw)
      if M.is_known_instance(raw) then
        return true, raw, nil
      end
      return false,
        nil,
        ("'%s' has no self-hosted runner (%s)"):format(raw, table.concat(M.REPOS, ", "))
    end,
    complete = function(arg_lead)
      return vim.tbl_filter(function(name)
        return arg_lead == "" or name:sub(1, #arg_lead) == arg_lead
      end, M.REPOS)
    end,
  })
end

---@return table[]
function M.routes()
  local repo_arg = { { name = "repo", type = "MYPLUGINS_RUNNER_REPO", optional = true } }
  return {
    {
      path = { "runner", "start" },
      args = repo_arg,
      desc = "Start the self-hosted GitHub Actions runners of one private repo, each of its folders <repo> and <repo>+<n> (or all of them: see M.REPOS), in terminal.nvim splits runner-<folder>. Blocked on the workstation (EDR)",
      run = function(ctx)
        M.start(ctx.args.repo)
      end,
    },
    {
      path = { "runner", "stop" },
      args = repo_arg,
      desc = "Stop the terminal jobs of one repo's runners, each of its folders (or all of them)",
      run = function(ctx)
        M.stop(ctx.args.repo)
      end,
    },
    {
      path = { "runner", "status" },
      args = repo_arg,
      desc = "Ask GitHub whether the runners of one repo (or all), a line per folder <repo> and <repo>+<n>, are online/offline and busy (gh api)",
      run = function(ctx)
        M.status(ctx.args.repo)
      end,
    },
    {
      path = { "runner", "autostart", "on" },
      desc = "Start all runners at every logon (a scheduled task 'GitHub Runners' running scripts/runners.ps1 ensure all). Blocked on the workstation (EDR)",
      run = function()
        M.autostart("on")
      end,
    },
    {
      path = { "runner", "autostart", "off" },
      desc = "Remove the scheduled task that starts the runners at logon",
      run = function()
        M.autostart("off")
      end,
    },
    {
      path = { "runner", "autostart", "status" },
      desc = "Is the scheduled task that starts the runners at logon set up?",
      run = function()
        M.autostart("status")
      end,
    },
  }
end

return M
