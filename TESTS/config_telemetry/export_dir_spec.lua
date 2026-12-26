-- TESTS/config_telemetry/export_dir_spec.lua -- the default target of `:RATelemetry export-all`:
-- `$TELEMETRY_VAULT/<host|Workstation>/<YYYY-MM-DD>`, without that variable
-- `$REPOS_DIR/tasks-vault/_Telemetry/<host|Workstation>/<YYYY-MM-DD>`, and no target at all when it cannot be one.

return function(H)
  local eq, ok = H.eq, H.ok
  local telemetry = require("config.telemetry")
  local machine = require("machine")

  local saved_repos = vim.env.REPOS_DIR
  local saved_vault = vim.env.TELEMETRY_VAULT
  local real_is = machine.is
  local uv = vim.uv or vim.loop
  local real_host = uv.os_gethostname
  local base = vim.fs.normalize(vim.fn.tempname()) .. "_repos"

  local function run()
    local today = os.date("%Y-%m-%d")
    vim.env.TELEMETRY_VAULT = nil

    vim.env.REPOS_DIR = nil
    eq(telemetry.export_dir(), nil, "no REPOS_DIR: no target")

    vim.env.REPOS_DIR = base
    eq(
      telemetry.export_dir(),
      nil,
      "no vault under REPOS_DIR: no target (the command does not create a vault)"
    )

    vim.fn.mkdir(base .. "/tasks-vault", "p")
    eq(telemetry.export_dir(), nil, "a vault without the _Telemetry archive: still no target")

    vim.fn.mkdir(base .. "/tasks-vault/_Telemetry", "p")
    machine.is = function()
      return false
    end
    uv.os_gethostname = function()
      return "OHANA.fritz.box"
    end
    eq(
      telemetry.export_dir(),
      base .. "/tasks-vault/_Telemetry/OHANA/" .. today,
      "a private machine files under its host name (up to the first dot), ISO date"
    )
    uv.os_gethostname = function()
      return ""
    end
    eq(
      telemetry.export_dir(),
      base .. "/tasks-vault/_Telemetry/PC/" .. today,
      "without a host name: PC, as before"
    )
    uv.os_gethostname = function()
      return "STEVESPC"
    end

    machine.is = function(role)
      return role == "workstation"
    end
    eq(
      telemetry.export_dir(),
      base .. "/tasks-vault/_Telemetry/Workstation/" .. today,
      "the workstation files under Workstation, whatever its host name"
    )

    local vault = base .. "/telemetry-vault"
    vim.env.TELEMETRY_VAULT = vault
    eq(
      telemetry.export_dir(),
      nil,
      "a TELEMETRY_VAULT that is not there: no target, and no fallback"
    )
    vim.fn.mkdir(vault, "p")
    eq(
      telemetry.export_dir(),
      vault .. "/Workstation/" .. today,
      "TELEMETRY_VAULT wins over the folder in the tasks-vault"
    )
    vim.env.REPOS_DIR = nil
    eq(telemetry.export_dir(), vault .. "/Workstation/" .. today, "it needs no REPOS_DIR")
    vim.env.REPOS_DIR = base
    vim.env.TELEMETRY_VAULT = ""
    eq(
      telemetry.export_dir(),
      base .. "/tasks-vault/_Telemetry/Workstation/" .. today,
      "an empty variable is no variable"
    )

    local built = telemetry.build({})
    ok(
      type(built.export) == "table" and built.export.dir == telemetry.export_dir,
      "build() hands the resolver to the plugin"
    )
    eq(
      built.export.exclude,
      { "WKDBook-Tricentis" },
      "build(): Tricentis work stays out of the tasks-vault export"
    )
    eq(built.retention_days, 60, "build(): per-day timing kept for 60 days")
  end

  local finished, err = pcall(run)
  machine.is = real_is
  uv.os_gethostname = real_host
  vim.env.REPOS_DIR = saved_repos
  vim.env.TELEMETRY_VAULT = saved_vault
  vim.fn.delete(base, "rf")
  if not finished then
    error(err, 0)
  end
end
