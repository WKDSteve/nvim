# Free room for the runner jobs: the drive their <runner>\_work lives on (cargo target, node_modules, installers).
# $Root may be a junction to another drive (OHANA: %USERPROFILE%\actions-runners -> D:\actions-runners); the drive
# of its target counts, not the drive of the link. Dot-sourced by runners.ps1; TESTS/plugin_repos/runner_space_spec.lua.

# The path $path really lives at: the target of a junction or symlink, else the path itself.
function Resolve-RunnerRoot([string] $path) {
  $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
  if (-not $item) { return $null }
  if ($item.LinkType -and $item.Target) { return @($item.Target)[0] }
  return $item.FullName
}

# @{ Drive = 'D:\'; FreeGB = 812 } for the drive below $root, $null when it cannot be read.
function Get-RunnerSpace([string] $root) {
  $real = Resolve-RunnerRoot $root
  if (-not $real) { return $null }
  try {
    $drive = [System.IO.DriveInfo]::new([System.IO.Path]::GetPathRoot($real))
    return @{ Drive = $drive.Name; FreeGB = [math]::Floor($drive.AvailableFreeSpace / 1GB) }
  } catch { return $null }
}
