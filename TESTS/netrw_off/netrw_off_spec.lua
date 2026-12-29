-- TESTS/netrw_off/netrw_off_spec.lua -- netrw stays off: on Neovim 0.13 its `:Explore` drops unsaved text.
-- init.lua says so before anything starts, and the two variables are what netrw's own plugin file looks at.

return function(H)
  local eq, ok = H.eq, H.ok

  local init = table.concat(vim.fn.readfile("init.lua"), "\n")
  local lazy = init:find("-- Bootstrap lazy.nvim", 1, true)
  for _, name in ipairs({ "loaded_netrw", "loaded_netrwPlugin" }) do
    local at = init:find("vim.g." .. name .. " = 1", 1, true)
    ok(at ~= nil and lazy ~= nil and at < lazy, "init.lua sets " .. name .. " before lazy starts")
  end

  -- and they are enough: a clean editor with them has no :Explore
  local function explore(cmd)
    local args = { vim.v.progpath, "--clean", "-n", "-i", "NONE", "--headless" }
    if cmd then
      vim.list_extend(args, { "--cmd", cmd })
    end
    vim.list_extend(args, { "-c", "echo exists(':Explore')", "-c", "qa!" })
    local out = vim.system(args, { text = true }):wait(30000)
    return vim.trim((out.stdout or "") .. (out.stderr or ""))
  end
  eq(explore("let g:loaded_netrw = 1 | let g:loaded_netrwPlugin = 1"), "0", "no :Explore with them")
end
