---@module 'plugins.personal.core.natives'
---@brief The native apps (own repos with a build artifact) next to the plugin checkouts, for `:MyNative`.
---@description
--- Native apps are no lazy specs: they are built, not loaded. This is their list: where the repo is, which
--- artifact a build produces, which paths feed it, the command that builds it and the one that builds and
--- installs it for the current user from the terminal (no downloaded setup.exe, which SmartScreen stops on a
--- managed workstation), the one that uninstalls it, and the tools the build needs. `hint` is what to do by hand
--- when there is no command. What to keep in step when a repo changes: docs/NOTES/builds/maintenance.md.
--- The same facts live in `scripts/sync-machine.ps1` (`$natives`) for the machine-switch check; keep both in step.

local M = {}

-- pwsh when there is one, else the Windows PowerShell every Windows has
local shell = vim.fn.executable("pwsh") == 1 and "pwsh" or "powershell"

---argv of a PowerShell script of the repo
---@param script string Relative to the repo
---@param ... string Arguments of the script
---@return string[]
local function ps(script, ...)
  return { shell, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, ... }
end

---@class Plugins.Personal.Native
---@field repo string "owner/repo"
---@field name string Folder below $REPOS_DIR
---@field artifact? string Path of the build result, relative to the repo (nil: a library or no known artifact)
---@field sources? string[] Paths whose newest commit decides whether the artifact is stale
---@field needs? string[] Tools of `bindings.usrcmds.native_repos.toolchain` the build needs
---@field build? string[] argv of a build (no install), run in the repo folder
---@field install? string[] argv of a build plus install for the current user, run in the repo folder
---@field uninstall? string[] argv that removes the installation of the current user, run in the repo folder
---@field hint? string What to run by hand (shown when there is no command; `desktop()` fills it in)

---A desktop app: every one has scripts/build-install.ps1 [-BuildOnly] and scripts/uninstall.ps1.
---@param entry Plugins.Personal.Native
---@return Plugins.Personal.Native
local function desktop(entry)
  entry.build = ps("scripts/build-install.ps1", "-BuildOnly")
  entry.install = ps("scripts/build-install.ps1")
  entry.uninstall = ps("scripts/uninstall.ps1")
  entry.hint = "scripts/build-install.ps1 [-BuildOnly], scripts/uninstall.ps1"
  return entry
end

---@type Plugins.Personal.Native[]
M.list = {
  desktop({
    repo = "WKDSteve/tasks-desktop",
    name = "tasks-desktop",
    artifact = "target/release/tasks-hub.exe",
    sources = { "crates", "ui", "Cargo.lock", "engine.lock" },
    needs = { "rust", "msvc", "node" },
  }),
  desktop({
    repo = "WKDSteve/rules-desktop",
    name = "rules-desktop",
    artifact = "target/release/rules-hub.exe",
    sources = { "crates", "ui", "Cargo.lock" },
    needs = { "rust", "msvc", "node" },
  }),
  desktop({
    repo = "WKDSteve/testing-desktop",
    name = "testing-desktop",
    artifact = "target/release/testing-hub.exe",
    sources = { "crates", "ui", "Cargo.lock", "engine.lock" },
    needs = { "rust", "msvc", "node" },
  }),
  desktop({
    repo = "WKDSteve/hub-desktop",
    name = "hub-desktop",
    artifact = "target/release/hub-desktop.exe",
    sources = { "crates", "ui", "Cargo.lock" },
    needs = { "rust", "msvc", "node" },
  }),
  -- build-install.ps1 hands over to scripts/setup.ps1, which configures build/ when it is not there
  desktop({
    repo = "WKDSteve/ai-desktop",
    name = "ai-desktop",
    artifact = "build/ai-desktop.exe",
    sources = { "src", "CMakeLists.txt" },
    needs = { "cmake", "mingw64" },
  }),
  -- phase 0: a headless player (NullBackend unless TAKT_LIBMPV_DIR / FFMPEG_DIR are set, docs/BUILD.md)
  desktop({
    repo = "WKDSteve/takt",
    name = "takt",
    artifact = "target/release/takt-player.exe",
    sources = { "apps", "crates", "Cargo.toml", "Cargo.lock" },
    needs = { "rust", "msvc" },
  }),
  -- two programs: pult.exe (command line) and pult-app.exe (the window, Start menu entry "pult")
  desktop({
    repo = "WKDSteve/pult",
    name = "pult",
    artifact = "target/release/pult-app.exe",
    sources = { "crates", "Cargo.toml", "Cargo.lock" },
    needs = { "rust", "msvc" },
  }),
  -- build-install.ps1 -BuildOnly hands over to scripts/build.ps1 (sink, host and app; it refuses while one of them
  -- runs and touches the exes, so a no-op build is current); the install puts programs and extension in
  -- %LOCALAPPDATA%\streamtap
  desktop({
    repo = "WKDSteve/streamtap",
    name = "streamtap",
    artifact = "desktop/target/release/streamtap-sink.exe",
    sources = { "desktop/crates", "desktop/Cargo.toml", "desktop/Cargo.lock" },
    needs = { "rust", "msvc" },
  }),
  desktop({
    repo = "WKDSteve/docmap-desktop",
    name = "docmap-desktop",
    artifact = "src-tauri/target/release/docmap-desktop.exe",
    sources = { "src", "src-tauri", "engine.lock" },
    needs = { "rust", "msvc", "tauri-cli" },
  }),
  -- no scripts/build-install.ps1 yet, so no command here (and no artifact: it would read "missing" for ever)
  {
    repo = "WKDSteve/telemetry.desktop",
    name = "telemetry.desktop",
    hint = "no build script yet, see Building in its README; a release has its own install.ps1",
  },
  {
    repo = "WKDSteve/appkit",
    name = "appkit",
    hint = "a library for the desktop apps, nothing to build on its own",
  },
}

---@param name string
---@return Plugins.Personal.Native|nil
function M.get(name)
  for _, native in ipairs(M.list) do
    if native.name == name then
      return native
    end
  end
  return nil
end

---@return string[]
function M.names()
  local out = {}
  for _, native in ipairs(M.list) do
    out[#out + 1] = native.name
  end
  return out
end

return M
