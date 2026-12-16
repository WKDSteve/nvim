--- `:checkhealth plugins.personal`: reports clones of personal plugins that lazy keeps in its
--- folder although the plugin loads from the repos folder (plugins.personal.core.orphans).
local M = {}

function M.check()
  vim.health.start("Left-behind plugin clones")
  local orphans = require("plugins.personal.core.orphans").current()
  if #orphans == 0 then
    vim.health.ok("no clone in lazy's folder is shadowed by a local checkout")
    return
  end
  for _, orphan in ipairs(orphans) do
    vim.health.warn(
      ("%s: unused clone %s (loads from %s)"):format(orphan.name, orphan.path, orphan.used)
    )
  end
  vim.health.info(
    "`:Lazy clean` removes them; tools that search lazy's folder would read their stale code"
  )
end

return M
