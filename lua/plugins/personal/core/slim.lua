---@module 'plugins.personal.core.slim'
--- Keeps the tests out of lazy's clones of the personal plugins.
---
--- A personal plugin that loads "remote" (lazy clones it from GitHub, the
--- workstation's default) gets a build step that narrows the clone with
--- `git sparse-checkout`: everything but `TESTS/`. The tests are about a third
--- of a plugin's working tree (tasks.nvim 9.9 -> 5.6 MB, testing.nvim
--- 14.7 -> 8.0 MB, measured 2026-12-16 on STEVESPC) and nothing at runtime
--- reads a plugin's own `TESTS/`. The sparse pattern lives in the clone's git
--- config, so every later checkout (`:Lazy update`, `:Lazy restore`) keeps it;
--- lazy's local-changes check (`git ls-files -d -m`) does not see the left-out
--- files. Probe and numbers: tasks-vault, report
--- ALL/ROADMAP/reports/2026-12-16_tests-in-eigene-repos.md.
---
--- Undo for one clone: `git -C <clone> sparse-checkout disable`.

local notify = require("lib.nvim.notify").create("[plugins.personal]")

local M = {}

--- Sparse patterns (non-cone): the whole tree except the top-level TESTS/.
M.PATTERNS = { "/*", "!/TESTS/" }

--- Narrow one clone. A failure is reported, never raised: the plugin works
--- with its tests too, so it must not count as a failed build.
---@param plugin { dir: string, name?: string }
---@return boolean ok
function M.narrow(plugin)
  local cmd = { "git", "-C", plugin.dir, "sparse-checkout", "set", "--no-cone" }
  vim.list_extend(cmd, M.PATTERNS)
  local done = vim.system(cmd, { text = true }):wait(60000)
  if not done or done.code ~= 0 then
    notify.warn(
      ("sparse checkout of %s failed, the clone keeps its tests: %s"):format(
        plugin.name or plugin.dir,
        vim.trim(done and done.stderr or "")
      )
    )
    return false
  end
  return true
end

---@param build any
---@return boolean
local function has_narrow(build)
  if build == M.narrow then
    return true
  end
  if type(build) == "table" then
    for _, step in ipairs(build) do
      if step == M.narrow then
        return true
      end
    end
  end
  return false
end

--- The build file lazy runs for a spec without `build` (`build.lua`, then
--- `build/init.lua`, as lazy.manage.task.plugin looks them up). Setting
--- `build` turns that lookup off, so the wrapped spec runs it itself.
---@param plugin { dir: string }
function M.build_file(plugin)
  for _, rel in ipairs({ "build.lua", "build/init.lua" }) do
    local file = plugin.dir .. "/" .. rel
    if vim.uv.fs_stat(file) then
      local chunk, err = loadfile(file)
      if not chunk then
        error(err)
      end
      chunk()
      return
    end
  end
end

--- Put the narrowing in front of the spec's own build step (string, function
--- or list of them). Idempotent: the spec files are evaluated more than once
--- per session (see plugins.control.mode `add`).
---@param spec LazyPluginSpec
function M.wrap(spec)
  local own = spec.build
  if has_narrow(own) then
    return
  end
  if own == nil then
    spec.build = { M.narrow, M.build_file }
  elseif own == false then
    spec.build = M.narrow
  elseif type(own) == "table" then
    local list = { M.narrow }
    vim.list_extend(list, own)
    spec.build = list
  else
    spec.build = { M.narrow, own }
  end
end

return M
