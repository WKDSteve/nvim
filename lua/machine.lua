---@module 'machine'
---@brief Machine-role detection for per-machine config/plugin behavior overrides.
---@description
--- Reads the `NVIM_MACHINE_ROLE` environment variable (case-insensitive, surrounding
--- whitespace ignored).
--- Cross-platform: `vim.env` works the same on Windows/Linux/macOS, only how
--- you *set* a persistent env var differs by OS/shell:
---   Windows (persists across sessions): setx NVIM_MACHINE_ROLE workstation
---   POSIX (add to shell rc, e.g. .bashrc/.zshrc):
---     export NVIM_MACHINE_ROLE=workstation
---
--- Unset or blank → "default" (today's PC behavior: local dev checkouts,
--- full github_stats fetching, ...). Any other value that is not in ROLES is
--- most likely a typo of "workstation", so it takes the strict side: the role
--- is "workstation" (all its locks apply), `machine.unknown()` is true and one
--- error at startup names the value. Add a new role by adding it to ROLES
--- below; callers then gate behavior with `machine.is("that_role")`.
---
--- Config-wide utility (not tied to plugins/personal): used from plugin specs,
--- lsp/init.lua, config/lazy/init.lua and elsewhere to gate per-machine policy.

local M = {}

local notify = require("lib.nvim.notify").create("[machine]")

---@alias MachineRole "default"|"workstation"

--- Known roles. Extend this when a new per-machine behavior split is needed.
---@type table<string, boolean>
local ROLES = {
  default = true,
  workstation = true,
}

---@type MachineRole
local role = "default"
local unknown = false

do
  local env_value = vim.env.NVIM_MACHINE_ROLE
  -- Trimmed: cmd's `set NVIM_MACHINE_ROLE=workstation ` keeps the blank.
  local value = type(env_value) == "string" and vim.trim(env_value) or ""
  if value ~= "" then
    local normalized = value:lower()
    if ROLES[normalized] then
      role = normalized
    else
      -- once per start: the module is loaded once
      role, unknown = "workstation", true
      notify.error(
        (
          "Unknown NVIM_MACHINE_ROLE '%s': the workstation locks apply. "
          .. "Valid: empty, 'default', 'workstation'."
        ):format(env_value)
      )
    end
  end
end

---@return MachineRole
function M.role()
  return role
end

---Is the variable set to something that is no role? `role()` then says "workstation" for the sake
---of its locks; what would change the machine because it *is* the workstation asks this first.
---@return boolean
function M.unknown()
  return unknown
end

---@param r MachineRole
---@return boolean
function M.is(r)
  return role == r
end

return M
