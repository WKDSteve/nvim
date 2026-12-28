<#
.SYNOPSIS
  Richtet Claude Code auf dieser Maschine gemaess der in diesem Ordner
  versionierten Vorlagen ein (Env-Vars, ~/.claude/CLAUDE.md,
  ~/.claude/settings.json). Idempotent - auf jeder Maschine (und nach jedem
  Pull) erneut ausfuehrbar.

.USAGE
  pwsh -File setup-claude-code.ps1
#>

$ErrorActionPreference = 'Stop'

# CDX -> NOTES -> docs -> nvim-config-root
$nvimConfig = (Get-Item $PSScriptRoot).Parent.Parent.Parent.FullName
$claudeDir  = Join-Path $HOME '.claude'

Write-Host "NVIM_CONFIG_DIR = $nvimConfig"

# --- 1. Env-Variablen (User-Scope) -----------------------------------------

function Set-UserEnvVar($name, $value) {
    $current = [Environment]::GetEnvironmentVariable($name, 'User')
    if ($current -eq $value) {
        Write-Host "  $name bereits korrekt gesetzt."
        return
    }
    [Environment]::SetEnvironmentVariable($name, $value, 'User')
    Write-Host "  $name gesetzt: $value"
}

Write-Host "`n[1/3] Env-Variablen"
Set-UserEnvVar -name 'NVIM_CONFIG_DIR' -value $nvimConfig
# Alter Name, fuer aeltere Skripte/Notizen weiter gesetzt.
Set-UserEnvVar -name 'NVIM_CONFIG' -value $nvimConfig

$reposDir = [Environment]::GetEnvironmentVariable('REPOS_DIR', 'User')
if (-not $reposDir) {
    do {
        $reposDir = Read-Host '  REPOS_DIR ist auf dieser Maschine nicht gesetzt. Pfad zur Repos-Wurzel eingeben (z.B. B:\repos)'
        if ($reposDir -and -not (Test-Path $reposDir)) {
            Write-Host "  Pfad '$reposDir' existiert nicht - bitte erneut eingeben." -ForegroundColor Yellow
            $reposDir = $null
        }
    } while (-not $reposDir)
    Set-UserEnvVar -name 'REPOS_DIR' -value $reposDir
} else {
    Write-Host "  REPOS_DIR bereits gesetzt: $reposDir"
}

# RULES_VAULT: Wurzel des Repos rules-vault (Regelwerke, rulesets/lua und rulesets/native). Jede Sitzung laedt dessen
# Kontext-Dokumente (Schritt [rules] unten), deshalb wird er hier geklont bzw. per ff-Pull aktuell gehalten; mit
# fremden Aenderungen oder auf einem anderen Branch nur eine Warnung (rules-vault.js ensure, nur git).
$rulesVault = [Environment]::GetEnvironmentVariable('RULES_VAULT', 'User')
$rulesVaultDir = if ($rulesVault) { $rulesVault } else { Join-Path $reposDir 'rules-vault' }
$rulesVaultJs = Join-Path $PSScriptRoot 'rules-vault.js'
if (Get-Command node -ErrorAction SilentlyContinue) {
    node $rulesVaultJs ensure $rulesVaultDir
} else {
    Write-Host "  node fehlt: rules-vault nicht geklont/aktualisiert." -ForegroundColor Yellow
}
if (-not $rulesVault) {
    $candidate = Join-Path $reposDir 'rules-vault'
    if (Test-Path $candidate) {
        Set-UserEnvVar -name 'RULES_VAULT' -value $candidate
    } else {
        Write-Host "  RULES_VAULT nicht gesetzt und $candidate fehlt: Repo rules-vault klonen, dann das Skript erneut ausfuehren." -ForegroundColor Yellow
    }
} else {
    Write-Host "  RULES_VAULT bereits gesetzt: $rulesVault"
}

# TESTING_TRUST_ROOTS: testing.nvim fuehrt die .testing.lua eines Projekts erst aus, wenn es vertraut ist (Workspace
# trust, docs/CONFIG.md). Alle eigenen Repos unter $REPOS_DIR gelten als vertraut; sonst enden lokale Laeufe
# (scripts/test.sh, :Testing) mit Exit 2. Vertraut sind die eigenen Wurzeln: $REPOS_DIR, die nvim-Config (sie liegt
# unter AppData, nicht unter $REPOS_DIR) und der Worktree-Ordner der Claude-App (dort legen die Sitzungen ihre
# Worktrees aller Repos an; ein Worktree erbt den Trust nur von einem vertrauten Haupt-Checkout). Eine schon gesetzte
# Liste (';'-getrennt) bleibt stehen, fehlende eigene Wurzeln kommen hinten dazu, ohne Dubletten
# (tasks-vault nvim-config/ci-commit-ohne-wsl-verweigert-config-worktrees).

# The worktree folder of the Claude desktop app (Settings > Code), or $null. The app keeps it in
# preferences.chillingSlothLocation.customPath of claude_desktop_config.json; that key is the app's own, not a
# documented one, so a missing or unreadable file, a missing key or a path that is no folder adds nothing (a fixed
# D:\ClaudeWorktrees would trust a folder that may not exist or belong to anyone on another machine).
function Get-ClaudeWorktreeRoot([string[]]$configFiles) {
    foreach ($f in $configFiles) {
        if (-not $f -or -not (Test-Path -LiteralPath $f -PathType Leaf)) { continue }
        try { $j = Get-Content -LiteralPath $f -Raw | ConvertFrom-Json } catch { continue }
        $p = $j.preferences.chillingSlothLocation.customPath
        if ($p -is [string] -and $p -and (Test-Path -LiteralPath $p -PathType Container)) { return $p }
    }
    return $null
}

# $current with every entry of $wanted that it lacks appended. Entries compare without case and without a trailing
# \ or /; the existing entries stay as they are; empty or $null wanted entries are skipped. Unchanged input comes back
# unchanged (the caller then writes nothing).
function Merge-TrustRoots([string]$current, [string[]]$wanted) {
    $seen = @{}
    $out = [System.Collections.Generic.List[string]]::new()
    foreach ($e in @($current -split ';')) {
        if (-not $e -or -not $e.Trim()) { continue }
        $seen[$e.Trim().TrimEnd('\', '/').ToLowerInvariant()] = $true
        $out.Add($e)
    }
    $added = $false
    foreach ($e in $wanted) {
        if (-not $e -or -not $e.Trim()) { continue }
        $k = $e.Trim().TrimEnd('\', '/').ToLowerInvariant()
        if ($seen.ContainsKey($k)) { continue }
        $seen[$k] = $true
        $out.Add($e.Trim())
        $added = $true
    }
    if (-not $added) { return $current }
    return ($out -join ';')
}

$appConfigs = @(Join-Path $env:APPDATA 'Claude\claude_desktop_config.json')
$appConfigs += @(Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'Packages') -Filter 'Claude_*' -Directory -ErrorAction SilentlyContinue |
    ForEach-Object { Join-Path $_.FullName 'LocalCache\Roaming\Claude\claude_desktop_config.json' })
$worktreeRoot = Get-ClaudeWorktreeRoot $appConfigs
if (-not $worktreeRoot) {
    Write-Host "  Worktree-Ordner der Claude-App nicht gefunden (kein eigener in den Code-Einstellungen): nicht in TESTING_TRUST_ROOTS."
}
$trustRoots = [Environment]::GetEnvironmentVariable('TESTING_TRUST_ROOTS', 'User')
$mergedRoots = Merge-TrustRoots $trustRoots @($reposDir, $nvimConfig, $worktreeRoot)
if ($mergedRoots -ne $trustRoots) {
    Set-UserEnvVar -name 'TESTING_TRUST_ROOTS' -value $mergedRoots
} else {
    Write-Host "  TESTING_TRUST_ROOTS bereits vollstaendig: $trustRoots"
}

# Zustand ausserhalb von AppData: Die Claude-Desktop-App (MSIX) leitet neue Dateien ihrer Sitzungen unter
# %LOCALAPPDATA% in ihren eigenen Ordner um (Packages\Claude_...\LocalCache\Local); Programme ausserhalb (der Hub von
# testing-desktop, das Neovim im Terminal, Runner) sehen sie nie, und eine Sitzung sieht spaetere Laeufe von aussen
# nicht mehr. XDG_STATE_HOME legt stdpath('state') jedes Neovim (testing.nvim: last.json, ci.json, Sperren) nach
# %USERPROFILE%\.local\state\nvim-data, die Messwerte und den Export von testing.nvim nach .local\share\testing.
# Neovim liest die Variable auch unter Windows; scripts/test.sh setzt sie fuer die Specs selbst um. Einmal umziehen:
# node docs/NOTES/CDX/move-state-out-of-appdata.mjs (tasks-vault testing-desktop/hub-zeigt-alte-lokale-laeufe-...).
# Eine schon gesetzte Variable bleibt stehen, solange sie nicht unter %LOCALAPPDATA% zeigt.
$stateHome = Join-Path $HOME '.local\state'
$testingShare = Join-Path $HOME '.local\share\testing'
$localApp = [Environment]::GetFolderPath('LocalApplicationData').TrimEnd('\') + '\'
foreach ($var in @(
        @{ name = 'XDG_STATE_HOME'; value = $stateHome },
        @{ name = 'TESTING_METRICS_FILE'; value = (Join-Path $testingShare 'metrics.jsonl') },
        @{ name = 'TESTING_EXPORT_DIR'; value = (Join-Path $testingShare 'export') }
    )) {
    $current = [Environment]::GetEnvironmentVariable($var.name, 'User')
    if ($current -and -not $current.StartsWith($localApp, [StringComparison]::OrdinalIgnoreCase)) {
        Write-Host "  $($var.name) bereits gesetzt: $current"
    } else {
        Set-UserEnvVar -name $var.name -value $var.value
    }
}
New-Item -ItemType Directory -Force -Path $stateHome, $testingShare | Out-Null

# TESTING_SNAPSHOT_DIR: testing.nvim legt die Snapshots von `ci commit` und `ci --snapshot` (auch die warmen je Repo)
# sonst unter %TEMP%\testing\snap ab, also auf dem Systemlaufwerk. Ist C: klein (OHANA: 119 GB, oft unter 2 GB frei),
# endet jeder Prueflauf mit INFRA oder `os error 112` (tasks-vault ALL/platte-c-laeuft-voll-...). Gewaehlt wird das
# lokale Festplattenlaufwerk (DriveType 3) ausser dem Systemlaufwerk mit dem meisten freien Platz, darauf
# <Laufwerk>:\testing-snap: kein AppData (MSIX-Umleitung der Claude-App), WSL und Container sehen es als /mnt/<x>.
# Gibt es kein anderes lokales Laufwerk, bleibt die Variable ungesetzt (Vorgabe %TEMP%). Eine schon gesetzte Variable
# bleibt stehen, solange sie nicht unter %LOCALAPPDATA% zeigt; wer einen anderen Ort will, setzt sie vorher von Hand.
function Select-SnapshotBase($drives, [string] $systemDrive) {
    $pick = @($drives | Where-Object { $_.DriveType -eq 3 -and $_.DeviceID -ine $systemDrive } |
            Sort-Object -Property FreeSpace -Descending)
    if ($pick.Count -eq 0) { return $null }
    return "$($pick[0].DeviceID)\testing-snap"
}
$snapCurrent = [Environment]::GetEnvironmentVariable('TESTING_SNAPSHOT_DIR', 'User')
if ($snapCurrent -and -not $snapCurrent.StartsWith($localApp, [StringComparison]::OrdinalIgnoreCase)) {
    Write-Host "  TESTING_SNAPSHOT_DIR bereits gesetzt: $snapCurrent"
} else {
    $drives = @(Get-CimInstance -ClassName Win32_LogicalDisk -ErrorAction SilentlyContinue)
    $snapBase = Select-SnapshotBase $drives $env:SystemDrive
    if ($snapBase) {
        New-Item -ItemType Directory -Force -Path $snapBase | Out-Null
        Set-UserEnvVar -name 'TESTING_SNAPSHOT_DIR' -value $snapBase
    } else {
        Write-Host "  TESTING_SNAPSHOT_DIR nicht gesetzt: kein lokales Laufwerk ausser $env:SystemDrive (Snapshots bleiben unter %TEMP%)."
    }
}

# GODEBUG=asyncpreemptoff=1: Programme in Go (gh, podman) starten auf einer vollen Maschine viel schneller; gh ist auch
# der Anmeldehelfer von git, jedes fetch und push startet es. Gemessen auf STEVESPC unter Volllast, Median: gh 12 s
# gegen 3,7 s, podman 35 s gegen 7,7 s. Gilt fuer jedes Go-Programm des Kontos; eines mit langer Rechenschleife ohne
# Aufrufe kann traeger werden (dann die Variable loeschen). Nicht auf der Workstation (die Task ist not-on-workstation:
# dort laeuft kein Runner, und andere Programme der Arbeit bleiben unberuehrt). Andere Eintraege der Liste bleiben, ein von Hand gesetztes
# asyncpreemptoff auch (tasks-vault ALL/godebug-asyncpreemptoff-1-fuer-alle-sitzungen-und-runner, Stefan 2026-12-25).
function Merge-GoDebug([string] $current, [string] $role) {
    if ($role -eq 'workstation') { return $current }
    $entries = @($current -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if (@($entries | Where-Object { $_ -like 'asyncpreemptoff=*' }).Count -gt 0) { return $current }
    return (@($entries) + 'asyncpreemptoff=1') -join ','
}
# A variable set a moment ago is not in the environment of this process yet: the scopes are asked as well.
$goRole = @($env:NVIM_MACHINE_ROLE) + @('User', 'Machine' | ForEach-Object { [Environment]::GetEnvironmentVariable('NVIM_MACHINE_ROLE', $_) }) |
    Where-Object { $_ } | Select-Object -First 1
$goDebug = Merge-GoDebug ([Environment]::GetEnvironmentVariable('GODEBUG', 'User')) $goRole
if ($goDebug) { Set-UserEnvVar -name 'GODEBUG' -value $goDebug }

# PATH: die Befehle der Lua-Plugins aus ihren Checkouts, die Meldungen und Doku nennen: `testing`
# (z.B. "after a review: testing ci trust ..."), `tasks` und `rules` (je <repo>/bin/<befehl>.cmd). Ohne sie gibt es
# die Befehle nicht. Die Befehle der nativen Apps (tasks-desktop, hub-desktop, ...) legt deren install an
# (%LOCALAPPDATA%\appkit-family\bin), nicht dieses Skript. Roh ueber die Registry gelesen und als REG_EXPAND_SZ
# geschrieben: [Environment]::SetEnvironmentVariable wuerde %VAR%-Eintraege aufloesen.
foreach ($cli in @(
        @{ name = 'testing'; repo = 'testing.nvim' },
        @{ name = 'tasks'; repo = 'tasks.nvim' },
        @{ name = 'rules'; repo = 'rules.nvim' })) {
    $cliBin = Join-Path $reposDir "$($cli.repo)\bin"
    if (-not (Test-Path (Join-Path $cliBin "$($cli.name).cmd"))) {
        Write-Host "  $cliBin fehlt: Befehl $($cli.name) nicht auf dem PATH ($($cli.repo) klonen/pullen, Skript erneut ausfuehren)." -ForegroundColor Yellow
        continue
    }
    $envKey = Get-Item 'HKCU:\Environment'
    $userPath = $envKey.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    $entries = @($userPath -split ';' | Where-Object { $_ })
    if ($entries | Where-Object { $_.TrimEnd('\') -ieq $cliBin }) {
        Write-Host "  PATH enthaelt bereits $cliBin"
    } else {
        Set-ItemProperty -Path 'HKCU:\Environment' -Name 'Path' -Value (($entries + $cliBin) -join ';') -Type ExpandString
        # Set-ItemProperty sendet kein WM_SETTINGCHANGE; das unveraenderte Neusetzen einer anderen Variable ueber .NET
        # tut es, damit neu gestartete Shells den PATH sehen.
        [Environment]::SetEnvironmentVariable('REPOS_DIR', $reposDir, 'User')
        Write-Host "  PATH ergaenzt: $cliBin (neue Shells; die App erst nach einem Neustart)"
    }
}
# Kontrolle wie in einer neuen PowerShell: der PATH aus der Registry, darin <befehl>.cmd. Ein Alias oder eine Funktion
# gleichen Namens (Profil, z.B. zoxide) gewinnt in PowerShell vor dem .cmd: das wird genannt. Ohne Shim geht immer die
# lange Form, als einfache Zeile zum Kopieren (ohne Prompt-Zeichen).
$freshPath = @(
    [Environment]::GetEnvironmentVariable('Path', 'Machine'),
    [Environment]::GetEnvironmentVariable('Path', 'User')
) -join ';'
foreach ($name in @('testing', 'tasks', 'rules')) {
    $shim = $freshPath -split ';' | Where-Object { $_ } |
        ForEach-Object { Join-Path ([Environment]::ExpandEnvironmentVariables($_)) "$name.cmd" } |
        Where-Object { Test-Path $_ } | Select-Object -First 1
    $shadow = Get-Command $name -CommandType Alias, Function -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $shim) {
        Write-Host "  $name nicht auf dem PATH einer neuen Shell; Ersatz:" -ForegroundColor Yellow
        Write-Host "    nvim -n -i NONE --headless -u NONE -l $($reposDir.Replace('\', '/'))/$name.nvim/scripts/$name.lua <befehl>"
    } elseif ($shadow) {
        Write-Host "  $name ist in dieser PowerShell ein $($shadow.CommandType) ($($shadow.Definition)) und ueberdeckt $shim" -ForegroundColor Yellow
    } else {
        Write-Host "  $name -> $shim (neue PowerShell pruefen: Get-Command $name)"
    }
}

# TASKS_VAULT: Wurzel des Repos tasks-vault (Task-Vault: Areas mit ROADMAP/tasks, Backlog, Notizen, TOOLS). Der Hub
# von tasks-desktop und die CLI von tasks.nvim lesen sie; der Vault ist seit 2026-10-12 ein eigenes Repo, nicht
# mehr ein Ordner in WKDBooks. Auf jeder Maschine liegt er unter $REPOS_DIR/tasks-vault.
$tasksVault = [Environment]::GetEnvironmentVariable('TASKS_VAULT', 'User')
if (-not $tasksVault) {
    $candidate = Join-Path $reposDir 'tasks-vault'
    if (Test-Path $candidate) {
        Set-UserEnvVar -name 'TASKS_VAULT' -value $candidate
    } else {
        Write-Host "  TASKS_VAULT nicht gesetzt und $candidate fehlt: Repo tasks-vault klonen, dann das Skript erneut ausfuehren." -ForegroundColor Yellow
    }
} else {
    Write-Host "  TASKS_VAULT bereits gesetzt: $tasksVault"
}

# TASKS_MARKER_DOCS: Dokumente mit `<!-- GENERATED:plan ... -->`-Bloecken, die `tasks done` nach jedem Abschluss neu
# erzeugt (kommagetrennt; die CLI hat kein `setup`). Das Mobile-Projektdokument liegt im tasks-vault; vorhandene
# Eintraege bleiben, der Pfad wird nur ergaenzt.
$markerDoc = if ($reposDir) { Join-Path $reposDir 'tasks-vault\ALL\ROADMAP\projects\mobile-integration-mobil-apps-der-familien.md' } else { $null }
if ($markerDoc -and (Test-Path $markerDoc)) {
    $cur = [Environment]::GetEnvironmentVariable('TASKS_MARKER_DOCS', 'User')
    $have = @(($cur -split ',') | Where-Object { $_ })
    if ($have | Where-Object { $_.Trim() -ieq $markerDoc }) {
        Write-Host "  TASKS_MARKER_DOCS enthaelt bereits $markerDoc"
    } else {
        Set-UserEnvVar -name 'TASKS_MARKER_DOCS' -value (($have + $markerDoc) -join ',')
    }
} else {
    Write-Host "  TASKS_MARKER_DOCS: Mobile-Projektdokument fehlt (tasks-vault pullen, Skript erneut ausfuehren)." -ForegroundColor Yellow
}

# NVIM_MACHINE_ROLE (workstation | unset = privater Rechner) wird hier nicht gesetzt: lua/machine.lua der nvim-Config
# liest sie schon, und die Claude-Regeln (CLAUDE.global.md, Abschnitt Maschine) lesen dieselbe Variable. Gelesen wie
# machine.lua: Prozess-Umgebung, lower(), nur bekannte Rollen. Ist sie dort leer, aber im User- oder Machine-Scope
# gesetzt, kennt diese Shell sie nur noch nicht (Neustart noetig).
# BEGIN machine-role
$roleRaw = $env:NVIM_MACHINE_ROLE
$roleNote = ''
if (-not $roleRaw) {
    foreach ($scope in 'User', 'Machine') {
        $scopeValue = [Environment]::GetEnvironmentVariable('NVIM_MACHINE_ROLE', $scope)
        if ($scopeValue) {
            $roleRaw = $scopeValue
            $roleNote = " (nur im $scope-Scope; diese Shell/App kennt sie erst nach einem Neustart)"
            break
        }
    }
}
$machineRole = if ($roleRaw) { $roleRaw.ToLowerInvariant() } else { '' }
$isWorkstation = $machineRole -eq 'workstation'
if ($isWorkstation) {
    Write-Host "  Maschine: workstation (NVIM_MACHINE_ROLE)$roleNote" -ForegroundColor Yellow
} elseif ($machineRole -eq '' -or $machineRole -eq 'default') {
    Write-Host "  Maschine: privater Rechner (NVIM_MACHINE_ROLE$(if ($machineRole) { '=default' } else { ' nicht gesetzt' }))$roleNote"
    if (-not $machineRole -and ($env:USERDOMAIN -eq 'AzureAD' -or $env:COMPUTERNAME -like 'TRI-*')) {
        Write-Host "  Achtung: AzureAD-/TRI-Rechner ohne NVIM_MACHINE_ROLE. Ist das die Workstation, zuerst von Hand setzen:" -ForegroundColor Yellow
        Write-Host "    setx NVIM_MACHINE_ROLE workstation   (dann Terminal/App neu starten und dieses Skript erneut ausfuehren)" -ForegroundColor Yellow
    }
} else {
    Write-Host "  Maschine: unbekannte NVIM_MACHINE_ROLE '$roleRaw'$roleNote - nvim und die Skripte sperren wie auf der Workstation; Tippfehler?" -ForegroundColor Yellow
}
# END machine-role

Write-Host "  Hinweis: neu gesetzte User-Env-Vars gelten erst in neuen Shells/Sessions."

# --- 2. ~/.claude/CLAUDE.md (Symlink, Fallback Kopie) -----------------------

Write-Host "`n[2/3] CLAUDE.md"
New-Item -ItemType Directory -Path $claudeDir -Force | Out-Null

$claudeMdSource = Join-Path $PSScriptRoot 'CLAUDE.global.md'
$claudeMdTarget = Join-Path $claudeDir 'CLAUDE.md'

$targetItem = Get-Item -Path $claudeMdTarget -ErrorAction SilentlyContinue
$alreadyLinked = $targetItem -and $targetItem.LinkType -and ($targetItem.Target -eq $claudeMdSource)

if ($alreadyLinked) {
    Write-Host "  Symlink bereits korrekt."
} else {
    if (Test-Path $claudeMdTarget) {
        $backup = "$claudeMdTarget.bak-$(Get-Date -Format 'yyyyMMdd-HHmmssfff')"
        Move-Item $claudeMdTarget $backup -Force
        Write-Host "  Bestehende CLAUDE.md gesichert nach: $backup"
    }
    try {
        New-Item -ItemType SymbolicLink -Path $claudeMdTarget -Target $claudeMdSource | Out-Null
        Write-Host "  Symlink angelegt: $claudeMdTarget -> $claudeMdSource"
    } catch {
        Copy-Item $claudeMdSource $claudeMdTarget
        Write-Host "  Kein Symlink moeglich (Developer Mode / Admin noetig) - stattdessen kopiert."
        Write-Host "  Bei Aenderungen an CLAUDE.global.md dieses Skript erneut ausfuehren."
    }
}

# --- 3. ~/.claude/settings.json (Merge, ueber gemeinsames Node-Skript) -----
# Merge-Logik lebt in merge-claude-settings.js, geteilt mit
# setup-claude-code.sh (Linux/macOS), damit beide Plattformen nicht
# auseinanderlaufen.

Write-Host "`n[3/3] settings.json"

if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Error "node nicht gefunden. Wird sowohl fuer den Merge als auch fuer check-lua-hook.js gebraucht - bitte Node.js installieren und Skript erneut ausfuehren."
}

$templatePath = Join-Path $PSScriptRoot 'settings.global.json'
$settingsPath = Join-Path $claudeDir 'settings.json'
$mergeScript = Join-Path $PSScriptRoot 'merge-claude-settings.js'

node $mergeScript $templatePath $settingsPath $nvimConfig

# --- ~/.claude/rules: Kontext-Dokumente aus dem rules-vault -----------------
# Claude Code laedt ~/.claude/rules/*.md beim Start jeder Sitzung ohne Freigabedialog (Symlinks erlaubt). Je Datei
# rulesets/arbeit/kontext/*.md ein Link rules-vault-<name>.md (Fallback Kopie), auf der Workstation zusaetzlich
# kontext/workstation/*.md. Fremde Dateien in rules/ bleiben unberuehrt. $HOME ist das echte Profil (die
# MSIX-Virtualisierung der Claude-App betrifft nur AppData), also derselbe Ordner, den die App liest.
Write-Host "`n[rules] ~/.claude/rules aus dem rules-vault"
$rulesVaultNow = [Environment]::GetEnvironmentVariable('RULES_VAULT', 'User')
# '-' = kein Vault (ein leeres Argument verschluckt PowerShell 5.1 beim Aufruf von node)
$linkArgs = @('link', $(if ($rulesVaultNow) { $rulesVaultNow } else { '-' }), $claudeDir)
if ($isWorkstation) { $linkArgs += '--workstation' }
node $rulesVaultJs @linkArgs

# --- ~/.claude/skills: die versionierten Skills (skills/<name>/SKILL.md) -------
# Je Ordner unter skills/ ein Symlink ~/.claude/skills/<name> (Fallback Kopie, dann bei Aenderungen erneut
# ausfuehren). Ein vorhandener fremder Ordner gleichen Namens wird gesichert, nie ueberschrieben ohne Sicherung.
Write-Host "`n[skills] ~/.claude/skills aus skills/"
$skillsSource = Join-Path $PSScriptRoot 'skills'
$skillsTarget = Join-Path $claudeDir 'skills'
New-Item -ItemType Directory -Path $skillsTarget -Force | Out-Null
foreach ($skillDir in Get-ChildItem $skillsSource -Directory -ErrorAction SilentlyContinue) {
    if (-not (Test-Path (Join-Path $skillDir.FullName 'SKILL.md'))) { continue }
    $dest = Join-Path $skillsTarget $skillDir.Name
    $destItem = Get-Item -LiteralPath $dest -ErrorAction SilentlyContinue
    if ($destItem -and $destItem.LinkType -and ($destItem.Target -eq $skillDir.FullName)) {
        Write-Host "  $($skillDir.Name): Symlink bereits korrekt."
        continue
    }
    if ($destItem) {
        $same = $false
        if (-not $destItem.LinkType) {
            $a = Join-Path $dest 'SKILL.md'; $b = Join-Path $skillDir.FullName 'SKILL.md'
            $same = (Test-Path $a) -and ((Get-FileHash $a).Hash -eq (Get-FileHash $b).Hash) -and ((Get-ChildItem $dest -Recurse -File).Count -eq 1)
        }
        if ($same) {
            Remove-Item -LiteralPath $dest -Recurse -Force
        } else {
            $backup = "$dest.bak-$(Get-Date -Format 'yyyyMMdd-HHmmssfff')"
            Move-Item -LiteralPath $dest $backup -Force
            Write-Host "  $($skillDir.Name): Bestehenden Skill gesichert nach: $backup"
        }
    }
    try {
        New-Item -ItemType SymbolicLink -Path $dest -Target $skillDir.FullName | Out-Null
        Write-Host "  $($skillDir.Name): Symlink angelegt."
    } catch {
        Copy-Item $skillDir.FullName $dest -Recurse
        Write-Host "  $($skillDir.Name): kein Symlink moeglich - kopiert (bei Aenderungen das Skript erneut ausfuehren)."
    }
}

# --- LuaLS-Config fuer die Repos-Wurzel ------------------------------------
# Sitzungen mit cwd = $REPOS_DIR starten (Plugin lua-lsp) einen LuaLS ueber den
# ganzen Repos-Baum; ohne diese Datei laedt er tausende Dateien inkl. Worktrees
# vor (gemessen bis 5 GB). Kopie statt Link, damit kein Symlink-Recht noetig ist.
Write-Host "`n[luals] .luarc.jsonc fuer die Repos-Wurzel"
& (Join-Path $PSScriptRoot 'install-repos-luarc.ps1') -ReposDir $reposDir

# --- 4. Globale Git-Hooks (pre-push: kein Force-Push ueber fremde Commits) -----

Write-Host "`n[git] Globale Hooks"
$hookSource = if ($reposDir) { Join-Path $reposDir 'tasks-vault/TOOLS/scripts/git-global-hooks' } else { $null }
$hookTarget = Join-Path $HOME '.config/git/global-hooks'
if (-not $hookSource -or -not (Test-Path $hookSource)) {
    Write-Host "  Quelle fehlt ($hookSource): Repo tasks-vault klonen, dann das Skript erneut ausfuehren." -ForegroundColor Yellow
} else {
    New-Item -ItemType Directory -Path $hookTarget -Force | Out-Null
    # Alle Dateien (pre-push = Guard, die uebrigen reichen an den Hook des Repos weiter); Copy-Item laesst die LF-Zeilenenden (sh).
    Get-ChildItem $hookSource -File | ForEach-Object { Copy-Item $_.FullName (Join-Path $hookTarget $_.Name) -Force }
    $hooksPath = (git config --global --get core.hooksPath)
    $wanted = $hookTarget.Replace('\', '/')
    if (-not $hooksPath) {
        git config --global core.hooksPath $wanted
        Write-Host "  core.hooksPath gesetzt: $wanted"
    } elseif ($hooksPath.Replace('\', '/') -eq $wanted) {
        Write-Host "  core.hooksPath bereits gesetzt."
    } else {
        Write-Host "  core.hooksPath zeigt auf '$hooksPath' (fremd): nicht ueberschrieben. pre-push dort selbst einbinden." -ForegroundColor Yellow
    }
    Write-Host "  Hinweis: History-Rewrites brauchen ALLOW_FORCE_PUSH=1 (TOOLS/history-rewrite-runbook.md)."
}

# merge=ours in .gitattributes (generierte docs/map): Git kennt den Treiber nur, wenn er pro Rechner konfiguriert ist.
# Ohne ihn bleibt es beim Konflikt in pull --rebase --autostash, sobald eine Sitzung die Karte neu erzeugt hat.
git config --global merge.ours.driver true
Write-Host "  merge.ours.driver gesetzt."

# Der pre-push des Vaults liegt in .git/hooks (nicht versioniert, der globale Hook ruft ihn auf): prueft den gepushten
# Commit im Snapshot, nicht den geteilten Arbeitsbaum. Profil push (gate-own): nur die Areas des Pushs zaehlen. Auf
# jeder Maschine: auf der Workstation laesst der Hook selbst nur den Land-Guard laufen (NVIM_MACHINE_ROLE).
# --auto-trust (Freigabe der gepushten Commits fuer den runner-guard) gibt nur Stefan, einmal je Klon von Hand: das
# Skript uebernimmt es nur, wenn der installierte Hook es schon hat (trust_pushed), erteilt es nie und nimmt es nie
# zurueck.
Write-Host "`n[git] pre-push-Gate von tasks-vault"
$vaultRoot = if ($reposDir) { Join-Path $reposDir 'tasks-vault' } else { $null }
$testingDriver = if ($reposDir) { Join-Path $reposDir 'testing.nvim/scripts/testing.lua' } else { $null }
if (-not $vaultRoot -or -not (Test-Path $vaultRoot) -or -not (Test-Path $testingDriver)) {
    Write-Host "  tasks-vault oder testing.nvim fehlt unter '$reposDir': klonen, dann das Skript erneut ausfuehren." -ForegroundColor Yellow
} elseif (-not (Get-Command nvim -ErrorAction SilentlyContinue)) {
    Write-Host "  nvim nicht auf dem PATH: Hook nicht installiert." -ForegroundColor Yellow
} else {
    # The repository's own hook (<git-common-dir>/hooks/pre-push): a global core.hooksPath hook only hands over to it.
    $hookArgs = @('--run=push', '--verify=fast', '--snapshot')
    $commonDir = $null
    try { $commonDir = (& git -C $vaultRoot rev-parse --git-common-dir 2>$null) } catch { $commonDir = $null }
    # relative to the vault (".git") unless git says otherwise; no --path-format, that needs git 2.31
    if ($commonDir -and -not [System.IO.Path]::IsPathRooted($commonDir)) { $commonDir = Join-Path $vaultRoot $commonDir }
    $vaultHook = if ($commonDir) { Join-Path $commonDir 'hooks/pre-push' } else { $null }
    if ($vaultHook -and (Test-Path $vaultHook) -and (Get-Content -Raw $vaultHook).Contains('trust_pushed')) {
        $hookArgs += '--auto-trust'
        Write-Host "  --auto-trust bleibt (im installierten Hook freigegeben)."
    }
    & nvim -n -i NONE --headless -u NONE -l $testingDriver ci hook install @hookArgs "--root=$vaultRoot"
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  Hook nicht installiert (Exit $LASTEXITCODE), siehe Ausgabe oben." -ForegroundColor Yellow
    }
}

# Merge-Treiber tasks-index (tasks.nvim, vault_merge.lua): ROADMAP/TASKS.md ist generiert, ein Konflikt darin ist
# keiner. Der Treiber steht in der Git-Config des Vault-Klons (pro Maschine), die .gitattributes-Zeilen sind im Vault
# committet. Nur, wenn HEAD des Vaults die Zeilen schon hat: sonst schreibt `install` sie uncommittet in den geteilten
# Arbeitsbaum. Idempotent (schreibt nur die Config neu); auf jeder Maschine, auch der Workstation.
Write-Host "`n[git] Merge-Treiber von tasks-vault (tasks-index)"
$tasksDriver = if ($reposDir) { Join-Path $reposDir 'tasks.nvim/scripts/tasks.lua' } else { $null }
# try/catch: under ErrorActionPreference Stop, PowerShell 5.1 turns git's stderr (no HEAD yet) into a terminating error
$vaultAttrs = $null
if ($vaultRoot -and (Test-Path (Join-Path $vaultRoot '.git'))) {
    try { $vaultAttrs = (& git -C $vaultRoot show 'HEAD:.gitattributes' 2>$null) -join "`n" } catch { $vaultAttrs = $null }
}
if (-not $vaultRoot -or -not (Test-Path (Join-Path $vaultRoot '.git')) -or -not $tasksDriver -or -not (Test-Path $tasksDriver)) {
    Write-Host "  tasks-vault oder tasks.nvim fehlt unter '$reposDir': uebersprungen (klonen, dann das Skript erneut ausfuehren)." -ForegroundColor Yellow
} elseif (-not (Get-Command nvim -ErrorAction SilentlyContinue)) {
    Write-Host "  nvim nicht auf dem PATH: Treiber nicht installiert." -ForegroundColor Yellow
} elseif (-not $vaultAttrs -or -not $vaultAttrs.Contains('merge=tasks-index')) {
    Write-Host "  .gitattributes im HEAD von tasks-vault ohne merge=tasks-index: Vault pullen, dann das Skript erneut ausfuehren." -ForegroundColor Yellow
} else {
    & nvim -n -i NONE --headless -u NONE -l $tasksDriver merge-driver install "--vault=$vaultRoot"
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  Treiber nicht installiert (Exit $LASTEXITCODE), siehe Ausgabe oben." -ForegroundColor Yellow
    }
}

# Vault-Hooks (tasks.nvim, `tasks hook install`): pre-commit lehnt einen Commit mit veralteter, gestagter TASKS.md ab;
# pre-rebase lehnt im geteilten Hauptklon (nicht in einem Worktree) ein Rebase ab und verweist auf `tasks push`;
# post-merge warnt nach einem Fast-Forward-Pull. Setzt pull.rebase=true im Vault-Klon. Ueberschreibt nie einen fremden
# Hook derselben Namen; die globalen Hooks (core.hooksPath) reichen an diese weiter. Idempotent; auf jeder Maschine.
Write-Host "`n[git] Vault-Hooks von tasks-vault (pre-commit, pre-rebase, post-merge)"
if (-not $vaultRoot -or -not (Test-Path (Join-Path $vaultRoot '.git')) -or -not $tasksDriver -or -not (Test-Path $tasksDriver)) {
    Write-Host "  tasks-vault oder tasks.nvim fehlt unter '$reposDir': uebersprungen (klonen, dann das Skript erneut ausfuehren)." -ForegroundColor Yellow
} elseif (-not (Get-Command nvim -ErrorAction SilentlyContinue)) {
    Write-Host "  nvim nicht auf dem PATH: Hooks nicht installiert." -ForegroundColor Yellow
} else {
    & nvim -n -i NONE --headless -u NONE -l $tasksDriver hook install "--vault=$vaultRoot" | Out-Null
    # status prints one line per hook and exits 1 unless all three are installed and a pull rebases
    & nvim -n -i NONE --headless -u NONE -l $tasksDriver hook status "--vault=$vaultRoot"
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  Hooks nicht vollstaendig (Exit $LASTEXITCODE): ein fremder Hook gleichen Namens? Siehe Ausgabe oben." -ForegroundColor Yellow
    }
    # `git tp` im Vault-Klon = `tasks push --attempts=5` (git laesst `push` selbst nicht umbenennen); der volle Pfad,
    # weil `tasks` nicht in jeder Umgebung auf dem PATH liegt. Git haengt die Argumente an (`git tp HEAD`).
    $tasksBin = (Join-Path (Split-Path (Split-Path $tasksDriver)) 'bin/tasks').Replace('\', '/')
    & git -C $vaultRoot config --local alias.tp "!'$tasksBin' push --attempts=5"
    if ($LASTEXITCODE -eq 0) { Write-Host "  git tp = tasks push --attempts=5" }
    else { Write-Host "  Alias git tp nicht gesetzt (Exit $LASTEXITCODE)." -ForegroundColor Yellow }
}

# WKDBook-Tricentis und tricentis-vault werden nur von Hand gepusht (Kundendaten, Arbeitsaufgaben): der pre-push fragt
# nach (Terminal oder Neovim) und weist jeden unbestaetigten Push ab - Claude, Agenten, Plugin-Jobs, GUI-Clients.
# Auf jeder Maschine, auch der Workstation. Ein fremder pre-push bleibt, wie er ist (install.sh meldet ihn).
Write-Host "`n[git] pre-push nur von Hand: WKDBook-Tricentis, tricentis-vault"
$manualPushRepos = @()
if ($reposDir) {
    foreach ($name in @('WKDBook-Tricentis', 'tricentis-vault')) {
        $path = Join-Path $reposDir $name
        if (Test-Path (Join-Path $path '.git')) { $manualPushRepos += $path.Replace('\', '/') }
        else { Write-Host "  $name fehlt unter '$reposDir': uebersprungen." }
    }
}
# Der bash von Git for Windows, nicht der aus WindowsApps (WSL): der kennt keine Windows-Pfade wie C:/repos.
$bash = $null
if (Get-Command git -ErrorAction SilentlyContinue) {
    $candidate = Join-Path (Split-Path (Split-Path (Get-Command git).Source)) 'bin/bash.exe'
    if (Test-Path $candidate) { $bash = $candidate }
}
if (-not $bash) {
    $found = (Get-Command bash -ErrorAction SilentlyContinue).Source
    if ($found -and $found -notmatch 'WindowsApps') { $bash = $found }
}
$installSh = (Join-Path $PSScriptRoot '../../../scripts/git-hooks/install.sh').Replace('\', '/')
if ($manualPushRepos.Count -eq 0) {
    Write-Host "  Keines der beiden Repos vorhanden: nichts installiert."
} elseif (-not $bash) {
    Write-Host "  bash nicht gefunden (Git for Windows): Hook nicht installiert." -ForegroundColor Yellow
} else {
    & $bash $installSh --manual-push-only @manualPushRepos
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  Nicht ueberall installiert (Exit $LASTEXITCODE), siehe Ausgabe oben." -ForegroundColor Yellow
    }
}

Write-Host "`n[git] Commit-Signatur (Geraete-Registry fuer den runner-guard von testing.nvim)"
& (Join-Path $PSScriptRoot 'setup-git-signing.ps1')

$installTools = Join-Path $PSScriptRoot '..\..\..\scripts\install-tools\install-tools.ps1'
Write-Host "`n[optional] Dev-Toolchains (nvim/cpp/rust/web/tauri) per winget installieren?"
if ($isWorkstation) {
    # install-tools itself leaves out the ai family's tools there; build toolchains are allowed
    Write-Host "  Workstation: Bau-Toolchains ja; die Tools der ai-Familie werden hier ausgelassen." -ForegroundColor Yellow
}
Write-Host "  Was auf dieser Maschine schon da ist:"
& $installTools -Status
$profileAnswer = Read-Host '  Profile kommagetrennt (nvim,cpp,rust,web,tauri), all = alle, leer = ueberspringen'
if ($profileAnswer) {
    & $installTools -Profile ($profileAnswer -split '[,\s]+' | Where-Object { $_ })
}
Write-Host "  Die CLI-Tools der Plugins (lazygit, pandoc, poppler, ...) bringt nach dem Klonen der Repos:"
Write-Host "  pwsh -File `"$installTools`" -List   (dann ohne -List zum Installieren)"

Write-Host "`nFertig."
