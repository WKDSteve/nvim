<#
.SYNOPSIS
  Status, start and stop of the self-hosted GitHub Actions runners of this machine.

.DESCRIPTION
  One runner per private repository lives in %USERPROFILE%\actions-runners\<repo> (made by
  tasks-vault/TOOLS/scripts/self-hosted-runner/setup-runner.ps1, see tasks-vault/TOOLS/self-hosted-runner.md).
  A runner only takes jobs while its process runs; this script is the one way to look at that and to start it,
  for a person, for `:MyPlugins runner` and for a Claude Code session that needs a CI run.

  Actions:
    status  one line per runner: <repo> <local: running|stopped> <github: online|offline|missing> [busy];
            then an `env:` line for each runner whose .env lacks a setting or that runs with an older .env than the
            one there now (scripts/runner_env.ps1 -Check; exit 1 for those as well); a `space:` line when the drive
            the jobs build on (through a junction of the root, if any) has less than -MinFreeGB (default 20) free
            (scripts/runner_space.ps1; only a warning)
    start   start the runners that are not running (detached, hidden window); returns at once. Detached means
            outside this shell's process tree and job objects (WMI Win32_Process.Create), so a runner started from a
            Claude Code session outlives the session
    ensure  start, then wait until GitHub reports each one online (-WaitSeconds, default 90)
            start and ensure run the tool check first when a runner is about to be started and warn about
            MISSING/WARN lines (they never stop the start; -SkipCheck leaves the check out)
            start and ensure also write the job-started hook that keeps foreign code off the runner (pull requests,
            foreign actors, unreviewed commits of public repositories; testing.nvim docs/RUNNER-GUARD.md); -NoGuard
            leaves that out, `testing ci trust <owner/repo>` releases a commit after you reviewed it
            start and ensure also give each runner the longer wait for its worker, the cargo job limit and the
            job-completed hook of the window guard (scripts/runner_env.ps1), and keep the guard's watcher running
            (scripts/runner_window_guard.ps1 -Ensure: one window logger for the machine; each job's log then lists
            the windows the job opened)
    stop   stop the runner processes (a running job is cancelled)
    check   are the tools the workflows rely on here (git, gh, nvim, cargo, jq, shellcheck, Inno Setup, ...)? One
            line per tool, exit 1 when one is missing; also finds a ~/.cargo/bin whose programs vanished
            (scripts/runner_tools_check.ps1; takes no repo names)

  Repos: names (tasks.nvim) or `all` (every folder below the runner root). Exit code 0 when every named
  runner is in the wanted state, 1 when not, 2 for wrong usage.

  More than one runner per repository: a further instance lives in <root>\<repo>+<n> (setup-runner.ps1 -Instance <n>,
  registered as <COMPUTERNAME>-<repo>-<n>) and takes jobs of the same run in parallel. A repository name stands for
  all its instances (`ensure tasks-desktop` starts tasks-desktop and tasks-desktop+2); `tasks-desktop+2` names one
  (scripts/runner_names.ps1).

.EXAMPLE
  pwsh scripts/runners.ps1 status all
  pwsh scripts/runners.ps1 ensure tasks.nvim rules.nvim
#>
param(
  [Parameter(Mandatory, Position = 0)] [ValidateSet('status', 'start', 'ensure', 'stop', 'check')] [string] $Action,
  [Parameter(Position = 1, ValueFromRemainingArguments)] [string[]] $Repo = @('all'),
  [string] $Root = (Join-Path $env:USERPROFILE 'actions-runners'),
  [string] $Owner = 'WKDSteve',
  [int] $WaitSeconds = 90,
  [int] $MinFreeGB = 20,
  [switch] $SkipCheck,
  [switch] $NoGuard
)

$ErrorActionPreference = 'Stop'
# Same guard as runner_service.ps1: no runner runs on the workstation (MASCHINE-02, FALCON-11), whatever the action.
# Private only when the role is empty or 'default'; any other value counts as the workstation (lua/machine.lua).
$role = "$env:NVIM_MACHINE_ROLE".Trim().ToLowerInvariant()
if ($role -and $role -ne 'default') {
  if ($role -ne 'workstation') { Write-Output "unknown NVIM_MACHINE_ROLE '$env:NVIM_MACHINE_ROLE': treated as the workstation (valid: empty, 'default', 'workstation')" }
  Write-Output 'not on the workstation: no runner runs there'
  exit 2
}
# role guard ends here (TESTS/scripts/role_guard_spec.lua runs the script up to this line)
if ($Action -eq 'check') {
  & (Join-Path $PSScriptRoot 'runner_tools_check.ps1') -Owner $Owner
  exit $LASTEXITCODE
}
if (-not (Test-Path $Root)) {
  # No runner on THIS machine; the CI may still run on another machine's runner (one per machine and repo).
  Write-Output "no runners on this machine: $Root does not exist"
  Write-Output "  runners of other machines: gh api repos/$Owner/<repo>/actions/runners -q '.runners[] | .name + `" `" + .status'"
  exit 2
}

. (Join-Path $PSScriptRoot 'runner_names.ps1')
. (Join-Path $PSScriptRoot 'runner_space.ps1')
$names = @(Expand-RunnerFolder $Root $Repo)
foreach ($n in $names) {
  if (-not (Test-Path (Join-Path $Root "$n\run.cmd"))) { Write-Output "unknown runner: $n (no $Root\$n\run.cmd)"; exit 2 }
}

# A runner with a .service runs as a Windows service (scripts/runner_service.ps1): the service manager starts and stops
# its listener; start/ensure/stop leave it alone.
function Test-ServiceRunner([string] $name) {
  Test-Path (Join-Path $Root "$name\.service")
}

function Get-Listener([string] $name) {
  Get-CimInstance Win32_Process -Filter "Name = 'Runner.Listener.exe'" |
    Where-Object { Test-RunnerOwnsPath $Root $name $_.ExecutablePath }
}

function ConvertTo-Remote([string] $name, [int] $code, [string] $json) {
  # missing = GitHub does not know a runner with this machine's name for the repo
  if ($code -ne 0 -or -not $json) { return @{ status = 'unknown'; busy = $false } }
  $suffix = Get-RunnerRemoteSuffix $name
  $r = ($json | ConvertFrom-Json).runners | Where-Object { $_.name -like "*$suffix" } | Select-Object -First 1
  if (-not $r) { return @{ status = 'missing'; busy = $false } }
  return @{ status = $r.status; busy = [bool] $r.busy }
}

function Get-RemoteMany([string[]] $list) {
  # One `gh api` per repo takes about a second; eleven in a row were 12 s, and the wait loop and the final
  # status line each asked again (26 s for `ensure all` with nothing to start). Several at a time (PowerShell 7).
  # One question per repository, also when it has several runner folders (tasks-desktop, tasks-desktop+2).
  $answers = @{}
  $repos = @($list | ForEach-Object { Get-RunnerRepo $_ } | Select-Object -Unique)
  if ($PSVersionTable.PSVersion.Major -ge 7) {
    $got = $repos | ForEach-Object -ThrottleLimit 6 -Parallel {
      $out = gh api "repos/$($using:Owner)/$_/actions/runners" 2>$null
      [pscustomobject]@{ Name = $_; Code = $LASTEXITCODE; Json = ($out -join "`n") }
    }
  } else {
    $got = foreach ($n in $repos) {
      $out = gh api "repos/$Owner/$n/actions/runners" 2>$null
      [pscustomobject]@{ Name = $n; Code = $LASTEXITCODE; Json = ($out -join "`n") }
    }
  }
  $byRepo = @{}
  foreach ($g in $got) { $byRepo[$g.Name] = $g }
  foreach ($n in $list) {
    $g = $byRepo[(Get-RunnerRepo $n)]
    $answers[$n] = ConvertTo-Remote -name $n -code $g.Code -json $g.Json
  }
  return $answers
}

# Start-Detached / Get-RunnerEnvironment: the runner starts outside the job of whoever runs this script, without the
# variables of a Claude Code session (scripts/runner_detached.ps1).
. (Join-Path $PSScriptRoot 'runner_detached.ps1')

function Show([string] $name, $remote) {
  $local = if (Get-Listener $name) { 'running' } else { 'stopped' }
  if ($null -eq $remote) { $remote = (Get-RemoteMany @($name))[$name] }
  $line = '{0,-14} local={1,-8} github={2}' -f $name, $local, $remote.status
  if ($remote.busy) { $line += ' busy' }
  if (Test-ServiceRunner $name) { $line += ' service' }
  [Console]::WriteLine($line)
  return ($local -eq 'running' -and $remote.status -eq 'online')
}

switch ($Action) {
  'status' {
    $ok = $true
    $remotes = Get-RemoteMany $names
    foreach ($n in $names) { if (-not (Show $n $remotes[$n])) { $ok = $false } }
    # A runner reads .env only at its start: one that runs since before the last change builds without the
    # cargo job limit and waits 30 s for its worker. Only the lines that are not ok are shown.
    $envReport = @(& (Join-Path $PSScriptRoot 'runner_env.ps1') -Root $Root -Name $names -Check)
    if ($LASTEXITCODE -ne 0) { $ok = $false }
    $envReport | Where-Object { $_ -notmatch '^ok\s' } | ForEach-Object { [Console]::WriteLine("env: $_") }
    # The jobs build in <runner>\_work (cargo target included) on the drive of $Root, through a junction if there is
    # one. A full drive breaks release builds with os error 112 and says nothing before (tasks-vault
    # ALL/platte-c-laeuft-voll-...). Only a warning, the exit code stays the runners'.
    $space = Get-RunnerSpace $Root
    if ($space -and $space.FreeGB -lt $MinFreeGB) {
      [Console]::WriteLine(('space: only {0} GB free on {1} for the runner jobs (below {2} GB): free room there, or move {3} to another drive and leave a junction (mklink /J)' -f $space.FreeGB, $space.Drive, $MinFreeGB, $Root))
    }
    exit ([int] (-not $ok))
  }
  'stop' {
    foreach ($n in $names) {
      if (Test-ServiceRunner $n) {
        Write-Output "$n runs as a service: left alone (stop it with the service manager, or scripts/runner_service.ps1 remove $n)"
        continue
      }
      Get-Listener $n | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
      # run.cmd / Runner.Worker of this runner go with it; the wrapper cmd exits when the listener does
      Write-Output "$n stopped"
    }
  }
  { $_ -in 'start', 'ensure' } {
    # A runner keeps the PATH of the process that starts it, so this is the moment to look: a tool that is
    # missing now would turn a job red later (exit 127). Only a warning; the runners start in any case.
    # Skipped when every runner runs already (nothing is started) and with -SkipCheck.
    # A service runner is started by the service manager; a second listener next to it would take the same jobs.
    foreach ($n in @($names | Where-Object { Test-ServiceRunner $_ })) { Write-Output "$n runs as a service: not started here" }
    $toStart = @($names | Where-Object { -not (Test-ServiceRunner $_) -and -not (Get-Listener $_) })
    if ($toStart.Count -gt 0 -and -not $SkipCheck) {
      $report = @(& (Join-Path $PSScriptRoot 'runner_tools_check.ps1') -Owner $Owner 2>&1 | ForEach-Object { "$_" })
      $problems = @($report | Where-Object { $_ -match '^(MISSING|WARN)\s' })
      if ($problems.Count -gt 0) {
        Write-Output "warning: the tool check found $($problems.Count) problem(s); the runners start anyway (details: runners.ps1 check, -SkipCheck silences this)"
        $problems | ForEach-Object { Write-Output "  $_" }
      }
    }
    # On a busy machine a worker misses the 30 s of its hand-over and the job is lost before its first step, and
    # unlimited cargo builds of several runners at once drive the CPU to 100 % (CARGO_BUILD_JOBS=4).
    & (Join-Path $PSScriptRoot 'runner_env.ps1') -Root $Root -Name $names
    # The jobs' windows: one watcher for the machine, read by each runner's job-completed hook. Never stops a start.
    try { & (Join-Path $PSScriptRoot 'runner_window_guard.ps1') -Ensure } catch { Write-Output "warning: window-guard: $($_.Exception.Message)" }
    # Foreign code must not reach the runner: the job-started hook (testing.nvim, docs/RUNNER-GUARD.md) refuses pull
    # requests, foreign actors and unreviewed commits of public repositories. It lives in each runner's .env, which
    # the runner reads at its start, so this is the moment to (re)write it. Idempotent; -NoGuard leaves it out
    # (`testing ci runner-guard remove` takes it away again).
    if (-not $NoGuard) {
      $testingLua = if ($env:REPOS_DIR) { Join-Path $env:REPOS_DIR 'testing.nvim\scripts\testing.lua' } else { '' }
      if ($testingLua -and (Test-Path $testingLua)) {
        $guardOut = @(& nvim --headless -u NONE -l $testingLua ci runner-guard install "--runners=$Root" 2>&1 | ForEach-Object { "$_" })
        if ($LASTEXITCODE -ne 0) { Write-Output "warning: runner-guard install exited $LASTEXITCODE; the runners may be unguarded"; $guardOut | ForEach-Object { Write-Output "  $_" } }
      } else {
        Write-Output "warning: the testing.nvim checkout was not found (REPOS_DIR): the runners start WITHOUT the guard against foreign code"
      }
      # a runner reads .env only when it starts: those that run already are unguarded until stop and start
      $running = @($names | Where-Object { $toStart -notcontains $_ })
      if ($running.Count -gt 0) { Write-Output "note: running runners read the guard at their next start (runners.ps1 stop <repo>, then ensure): $($running -join ', ')" }
    }
    # The runner also inherits the user's dependency overrides (LIB_NVIM_DIR=<local checkout>), and scripts/test.sh
    # lets a set override win over .deps/, so CI would test the working tree instead of ci-verified. Take them out of
    # this process for the start only (user environment untouched), put them back afterwards.
    # (`:MyPlugins runner start` does the same from the editor: runner.lua, OVERRIDE_PATTERN -- keep both in step.
    # Known gaps, harmless today: overrides without the .nvim suffix such as SNACKS_DIR, and the old LIB_NVIM_PATH.)
    $overrides = @{}
    foreach ($e in Get-ChildItem Env: | Where-Object { $_.Name -match '^[A-Z0-9_]+_NVIM_DIR$' }) { $overrides[$e.Name] = $e.Value }
    try {
      foreach ($k in @($overrides.Keys)) { Remove-Item "Env:$k" }
      # Record the .env each runner starts with, so `status` can tell when it runs with an older one.
      if ($toStart.Count -gt 0) { & (Join-Path $PSScriptRoot 'runner_env.ps1') -Root $Root -Name $toStart -Started }
      foreach ($n in $toStart) {
        # (the list from above: asking the process table again for every runner is a CIM query each)
        # The runner takes the PATH of this process: scoop shims (stylua, luacheck, gh), Git and nvim must be on it.
        $runnerPid = Start-Detached -Exe (Join-Path $Root "$n\run.cmd") -Dir (Join-Path $Root $n)
        Write-Output "$n started (pid $runnerPid)"
      }
    }
    finally {
      foreach ($k in $overrides.Keys) { Set-Item "Env:$k" $overrides[$k] }
    }
    if ($Action -eq 'ensure') {
      $deadline = (Get-Date).AddSeconds($WaitSeconds)
      $pending = @($names)
      $remotes = @{}
      while ($pending.Count -gt 0 -and (Get-Date) -lt $deadline) {
        $round = Get-RemoteMany $pending
        foreach ($n in $round.Keys) { $remotes[$n] = $round[$n] }
        $pending = @($pending | Where-Object { $remotes[$_].status -ne 'online' })
        if ($pending.Count -gt 0) { Start-Sleep -Seconds 3 }
      }
      $ok = $true
      foreach ($n in $names) { if (-not (Show $n $remotes[$n])) { $ok = $false } }
      exit ([int] (-not $ok))
    }
  }
}
