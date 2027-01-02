-- Feature sheet: `<leader>_8` opens the slot with the Claude Code skills (lua/config/ui_statusline/skills_slot.lua) as
-- a float and closes it again, typed in the installed config. The skills are those of a throwaway project, so the
-- sheet does not depend on what this machine has below ~/.claude/skills: the working directory is a folder with one
-- own skill (`wkd-`) and one other. The text itself (order, wrapping, places) is held by
-- TESTS/ui_statusline_skills_slot_spec.lua. On CI and without an installed config: a skip.
local FLOAT = [[(function()
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(w).relative ~= "" then
      local lines = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(w), 0, -1, false)
      local text = table.concat(lines, "\n")
      local own, other = text:find("/wkd-sheet", 1, true), text:find("/alpha-sheet", 1, true)
      if text:find("This project", 1, true) and own and other and own < other then return true end
    end
  end
  return false
end)()]]

return {
  id = "nvim-config.skills-slot",
  feature = "nvim-config.skills-slot",
  title = "nvim-config: <leader>_8 lists the Claude Code skills, the own ones first, and closes the list again",
  task = "nvim-config/skills-wkd-meeting-wkd-inbox-und-wkd-zeit-bauen",
  config = "user",
  sizes = { { rows = 40, cols = 120 } },
  steps = {
    { wait = "package.loaded['lazy'] ~= nil", timeout = 10000, note = "the config is up" },
    { wait = "vim.fn.exists(':UI') == 2", timeout = 30000, note = "ui.nvim is there" },
    {
      lua = [[
        _G.H = dofile(vim.fn.getcwd() .. "/TESTS/sheets/fixtures/helpers.lua")
        local dir = H.tmpdir()
        H.write(dir .. "/.claude/skills/alpha-sheet/SKILL.md", "---\nname: alpha-sheet\ndescription: Another one.\n---\n")
        H.write(dir .. "/.claude/skills/wkd-sheet/SKILL.md", "---\nname: wkd-sheet\ndescription: An own one.\n---\n")
        vim.api.nvim_set_current_dir(dir)
        -- a machine without the markdown parser would ask here whether to install it, in the place of the list
        require("lib.nvim.treesitter.parser_policy").ensure = function() end]],
      note = "a throwaway project with an own skill and another one",
    },
    -- `ignore_errmsg`: the float sets its filetype twice, and undoing the markdown ftplugin of Neovim runs
    -- `silent! nunmap`, which leaves E31 in v:errmsg. The last step still looks for messages.
    { keys = "<Space>_8", ignore_errmsg = true, note = "slot 8" },
    {
      wait = FLOAT,
      timeout = 15000,
      note = "the float lists both under This project, the own one first",
    },
    { keys = "<Space>_8", ignore_errmsg = true, note = "slot 8 again" },
    { wait = "not " .. FLOAT, timeout = 15000, note = "the float is closed" },
    { expect = "H.no_errors()", note = "no error message on the way" },
  },
  judge = {
    "The list reads well: command, expected input and what it is for can be told apart at a glance",
  },
}
