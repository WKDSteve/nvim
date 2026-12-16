---@module 'plugins.personal.core.orphans'
--- Finds clones in lazy's plugin folder that no plugin uses any more: a repo that once loaded
--- "remote" (cloned to <root>/<name>) and now loads "dir" from the repos folder leaves its
--- clone behind. Neovim never loads it, but tools that look for a dependency under
--- stdpath("data")/lazy/<name> (testing.nvim's deps resolution) pick up its stale code.
---
--- `:Lazy clean` removes such folders (lazy lists every folder in its root that no plugin
--- claims). `:checkhealth plugins.personal` reports them (plugins/personal/health.lua).

local M = {}

---@class PersonalOrphan
---@field name string     folder name in lazy's root
---@field path string     the left-behind clone
---@field used string     the directory the plugin loads from instead

--- Pure: which root folders carry the name of a plugin that loads from somewhere else.
---@param root string                         lazy's plugin folder (forward slashes)
---@param entries string[]                    folder names in `root`
---@param plugins { name: string, dir: string }[]
---@return PersonalOrphan[]
function M.find(root, entries, plugins)
  local norm = function(p)
    return (p:gsub("\\", "/"):gsub("/+$", ""))
  end
  root = norm(root)
  local by_name = {}
  for _, plugin in ipairs(plugins) do
    by_name[plugin.name] = plugin
  end
  local found = {}
  for _, name in ipairs(entries) do
    local plugin = by_name[name]
    local inside = root .. "/" .. name
    if plugin and plugin.dir and norm(plugin.dir):lower() ~= inside:lower() then
      found[#found + 1] = { name = name, path = inside, used = norm(plugin.dir) }
    end
  end
  table.sort(found, function(a, b)
    return a.name < b.name
  end)
  return found
end

--- The orphans of the running Neovim, read from lazy's state.
---@return PersonalOrphan[]
function M.current()
  local ok, config = pcall(require, "lazy.core.config")
  if not ok then
    return {}
  end
  local root = config.options.root
  local entries = {}
  for name, kind in vim.fs.dir(root) do
    if kind == "directory" then
      entries[#entries + 1] = name
    end
  end
  local plugins = {}
  for _, plugin in pairs(config.plugins) do
    plugins[#plugins + 1] = { name = plugin.name, dir = plugin.dir }
  end
  return M.find(root, entries, plugins)
end

return M
