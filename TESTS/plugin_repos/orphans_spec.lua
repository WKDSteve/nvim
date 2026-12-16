-- TESTS/plugin_repos/orphans_spec.lua -- clones left in lazy's folder by a plugin that now loads "dir".
--
-- Such a clone is never loaded, but testing.nvim's deps resolution found a stale docmap.nvim
-- through one (2026-12-15); `:checkhealth plugins.personal` has to name it.

return function(H)
  local eq = H.eq
  package.loaded["plugins.personal.core.orphans"] = nil
  local orphans = require("plugins.personal.core.orphans")

  local root = "C:\\nvim-data\\lazy\\"
  local plugins = {
    { name = "docmap.nvim", dir = "E:/repos/docmap.nvim" }, -- "dir": the clone below is left behind
    { name = "lazy.nvim", dir = "C:/nvim-data/lazy/lazy.nvim" }, -- remote: its clone is in use
    { name = "tasks.nvim", dir = "C:\\NVIM-DATA\\lazy\\tasks.nvim\\" }, -- same place, other spelling
  }
  local entries = { "lazy.nvim", "docmap.nvim", "tasks.nvim", "foreign.nvim" }

  eq(orphans.find(root, entries, plugins), {
    { name = "docmap.nvim", path = "C:/nvim-data/lazy/docmap.nvim", used = "E:/repos/docmap.nvim" },
  }, "only the clone shadowed by a local checkout counts")

  eq(orphans.find(root, { "lazy.nvim" }, plugins), {}, "a clone a plugin loads from is no orphan")
  eq(
    orphans.find(root, { "foreign.nvim" }, plugins),
    {},
    "a folder without a plugin of its name is lazy's own clean case"
  )

  package.loaded["plugins.personal.core.orphans"] = nil
end
