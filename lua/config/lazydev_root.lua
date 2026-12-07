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
-- Filled the moment `lazydev.pkg` is first required (a one-shot searcher in front of `package.loaders` that loads the
-- real module and seeds it: `User LazyLoad` comes too late, lazydev has asked git by then; a `package.preload` entry
-- is passed over where another searcher sits before preload, as in testing.nvim's child editor, which puts its own
-- at the front and makes lazy.nvim's land before preload) and on DirChanged; never over an entry lazydev set.
-- Everything is guarded: a lazydev without `resolved` just keeps its old behaviour.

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

local MODULE = "lazydev.pkg"

---The one-shot searcher `setup()` puts in front of `package.loaders`; nil once it has fired.
---@type (fun(name: string): (fun(...): any)|nil)|nil
M._searcher = nil

---@param fn function
local function drop_searcher(fn)
  for i = #package.loaders, 1, -1 do
    if package.loaders[i] == fn then
      table.remove(package.loaders, i)
    end
  end
end

---Seed now (when lazydev.pkg is already loaded), the moment it is first required, and on every DirChanged. No
---process and no file read: one table write per directory.
function M.setup()
  if package.loaded[MODULE] then
    pcall(M.seed)
  elseif not M._searcher then
    -- Finds the real loader through the other searchers (what `require` would do next) and wraps it; a nested
    -- `require(name)` from in here would hit Lua's "loop or previous error loading module".
    local function searcher(name)
      if name ~= MODULE then
        return nil
      end
      for _, other in ipairs(package.loaders) do
        if other ~= searcher then
          local loader = other(name)
          if type(loader) == "function" then
            return function(...)
              drop_searcher(searcher)
              M._searcher = nil
              local mod = loader(...)
              -- `require` stores the module after this returns; seed() reads it from package.loaded
              package.loaded[name] = mod
              pcall(M.seed)
              return mod
            end
          end
        end
      end
      return nil
    end
    M._searcher = searcher
    table.insert(package.loaders, 1, searcher)
  end
  local group = vim.api.nvim_create_augroup("config_lazydev_root", { clear = true })
  vim.api.nvim_create_autocmd("DirChanged", {
    group = group,
    callback = function()
      pcall(M.seed)
    end,
  })
end

return M
