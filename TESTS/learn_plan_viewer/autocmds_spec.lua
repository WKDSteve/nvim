-- TESTS/learn_plan_viewer/autocmds_spec.lua -- opening a week page again (its window was left, the buffer is
-- still there) does not stack a second set of buffer autocommands.

---@param H table
return function(H)
  local eq = H.eq
  local config = require("bindings.usrcmds.learn_plan_viewer.config")

  local dir = H.tmpdir()
  local real_path, real_state = config.week_path, config.state_file
  config.week_path = function(n)
    return dir .. "/week-" .. n .. ".md"
  end
  config.state_file = function()
    return dir .. "/state.json"
  end

  local ok_run, err = pcall(function()
    H.write(dir .. "/week-1.md", "- [ ] one\n")
    require("bindings.usrcmds.learn_plan_viewer").enable()

    vim.cmd("LearnPlanViewer week 1")
    local buf = vim.api.nvim_get_current_buf()
    local function count(event)
      return #vim.api.nvim_get_autocmds({ event = event, buffer = buf })
    end
    local writes, wipes = count("BufWritePost"), count("BufWipeout")

    vim.cmd("enew")
    vim.cmd("LearnPlanViewer week 1")
    eq(vim.api.nvim_get_current_buf(), buf, "the same buffer is shown again")
    eq(count("BufWritePost"), writes, "no second BufWritePost handler")
    eq(count("BufWipeout"), wipes, "no second BufWipeout handler")
    vim.cmd("bwipeout! " .. buf)
  end)

  config.week_path, config.state_file = real_path, real_state
  pcall(vim.api.nvim_del_user_command, "LearnPlanViewer")
  require("bindings.usrcmds.learn_plan_viewer.statusline").reset()
  if not ok_run then
    error(err, 0)
  end
end
