---@module 'plugins.personal.core.repo_groups'
---@brief The repos next to the plugin checkouts that are neither a plugin nor a native app, for `:MyVaults` and `:MyWeb`.
---@description
--- Data only. `list.lua` has the plugins (from the lazy specs), `natives.lua` the native apps; this file has the two
--- groups left over: the vaults (data, no code) and the web pages of the apps (one HTML file each, built by the CI of
--- its app and opened from disk). `scripts/sync-machine.ps1` (`$extra`) names the ones the machine check looks at.

local M = {}

---@class Plugins.Personal.GroupRepo : Plugins.Personal.Entry
---@field desc string What it holds, one short phrase
---@field env? string Variable that names the folder when it is set (else `$REPOS_DIR/<name>`)
---@field with_plugins? boolean `:MyPlugins clone` clones it too: the config itself reads it
---@field manual_push? boolean Never pushed by a tool (`:MyGit hooks` installs the hook that refuses it)
---@field page? string The HTML file `:MyWeb open` opens, relative to the repo

---@type Plugins.Personal.GroupRepo[]
M.vaults = {
  {
    repo = "WKDSteve/rules-vault",
    name = "rules-vault",
    desc = "rules",
    env = "RULES_VAULT",
    with_plugins = true,
  },
  {
    repo = "WKDSteve/tasks-vault",
    name = "tasks-vault",
    desc = "tasks of the tools",
    env = "TASKS_VAULT",
    with_plugins = true,
  },
  {
    repo = "WKDSteve/tricentis-vault",
    name = "tricentis-vault",
    desc = "tasks of the job",
    manual_push = true,
  },
  { repo = "WKDSteve/telemetry-vault", name = "telemetry-vault", desc = "telemetry exports" },
  { repo = "WKDSteve/testing-results", name = "testing-results", desc = "test results" },
  { repo = "WKDSteve/github-stats-vault", name = "github-stats-vault", desc = "GitHub statistics" },
}

---@type Plugins.Personal.GroupRepo[]
M.web = {
  { repo = "WKDSteve/tasks-web", name = "tasks-web", desc = "tasks", page = "tasks.html" },
  { repo = "WKDSteve/rules-web", name = "rules-web", desc = "rules", page = "rules.html" },
  { repo = "WKDSteve/docmap-web", name = "docmap-web", desc = "docmap", page = "docmap.html" },
  { repo = "WKDSteve/testing-web", name = "testing-web", desc = "testing", page = "testing.html" },
  { repo = "WKDSteve/hub-web", name = "hub-web", desc = "hub", page = "hub.html" },
  { repo = "WKDSteve/casedesk-web", name = "casedesk-web", desc = "cases", page = "casedesk.html" },
  -- its page is only a file of the release, not of the repo
  { repo = "WKDSteve/telemetry.web", name = "telemetry.web", desc = "telemetry" },
  -- an app of its own (built and hosted, no single file to open)
  { repo = "WKDSteve/tasks-mobile", name = "tasks-mobile", desc = "tasks on the phone" },
}

return M
