---@module 'config.lazydev_root'
-- config/lazydev_root.lua -- answers lazydev.nvim's worktree question before it asks git.
--
-- lazydev.nvim (checked against ff2cbcb, `lua/lazydev/pkg.lua`) resolves the cwd to the main worktree in
-- `resolve_root()`: when `.git` is a file (a linked worktree, a submodule) it runs `git rev-parse` twice through
-- `vim.fn.systemlist`, synchronously on the main thread (~35 ms each, once per cwd and session; testing perf
-- 2026-11-20, sheet nvim-config.no-sync-spawn-on-open). lazydev has no option for the root, but it keeps the answer
-- in the public cache `require("lazydev.pkg").resolved[cwd]` and only asks git when that entry is nil.
--
-- What lazydev stores there today is no working mapping: its second call (`git -C <common-dir> rev-parse
-- --show-toplevel`) runs inside the `.git` folder and fails ("fatal: this operation must be run in a work tree",
-- git 2.53), and the error text becomes the `target`, which no path ever starts with. So `rewrite()` leaves every
-- path alone, exactly as with `false`. This module stores that `false` up front: the same behaviour, no process.
-- TESTS/lazydev_root/lazydev_root_spec.lua compares it with the real lazydev and turns red once lazydev's own
-- answer starts to map paths (then this needs the real target instead).
--
-- Filled when lazydev has loaded (its setup defers the first lookup with vim.schedule) and on DirChanged; never
-- over an entry lazydev set. Everything is guarded: a lazydev without `resolved` just keeps its old behaviour.

local M = {}

---The cache key lazydev uses: `vim.fs.normalize(vim.uv.cwd())`, nothing else.
---@param cwd string
---@return string
function M.key(cwd)
  return vim.fs.normalize(cwd)
end

---What to store for `cwd`: always `false` ("no rewriting"), the effective answer lazydev ff2cbcb gives for a
---repository with a `.git` folder, for no repository, and (see the header) for a linked worktree.
---@param _cwd string
---@return false
function M.compute(_cwd)
  return false
end

---Fill lazydev's cache entry for `cwd` (default: the current directory) when it is still empty.
---@param cwd? string
---@return boolean seeded
function M.seed(cwd)
  local pkg = package.loaded["lazydev.pkg"]
  if type(pkg) ~= "table" or type(pkg.resolved) ~= "table" then
    return false
  end
  cwd = cwd or vim.uv.cwd()
  if not cwd then
    return false
  end
  local key = M.key(cwd)
  if pkg.resolved[key] ~= nil then
    return false
  end
  pkg.resolved[key] = M.compute(cwd)
  return true
end

---Seed now (when lazydev is loaded), after lazydev loads, and on every DirChanged. File-free and process-free:
---one table write per directory change.
function M.setup()
  local group = vim.api.nvim_create_augroup("config_lazydev_root", { clear = true })
  local function try()
    pcall(function()
      -- loading `lazydev.pkg` is free once lazydev itself is loaded; before that, nothing to fill
      if package.loaded["lazydev"] and not package.loaded["lazydev.pkg"] then
        require("lazydev.pkg")
      end
      M.seed()
    end)
  end
  vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "LazyLoad",
    callback = function(ev)
      if ev.data == "lazydev.nvim" then
        try()
      end
    end,
  })
  vim.api.nvim_create_autocmd("DirChanged", { group = group, callback = try })
  try()
end

return M
