-- TESTS/learn_plan_viewer/args_spec.lua -- `:LearnPlanViewer` takes nothing or `week N`; other words are
-- refused instead of silently opening the last week.

---@param H table
return function(H)
  local eq = H.eq
  local config = require("bindings.usrcmds.learn_plan_viewer.config")

  local dir = H.tmpdir()
  local real_path, real_state, real_notify = config.week_path, config.state_file, vim.notify
  config.week_path = function(n)
    return dir .. "/week-" .. n .. ".md"
  end
  config.state_file = function()
    return dir .. "/state.json"
  end
  local messages = {}
  vim.notify = function(msg)
    messages[#messages + 1] = tostring(msg)
  end

  local ok_run, err = pcall(function()
    H.write(dir .. "/week-1.md", "one\n")
    H.write(dir .. "/week-2.md", "two\n")
    require("bindings.usrcmds.learn_plan_viewer").enable()

    for _, words in ipairs({ "2", "weeks 2", "week 2 3" }) do
      messages = {}
      vim.cmd("enew")
      vim.cmd("LearnPlanViewer " .. words)
      eq(vim.api.nvim_buf_get_name(0), "", words .. ": no page is opened")
      H.ok(
        table.concat(messages, "\n"):find(":LearnPlanViewer [week N]", 1, true) ~= nil,
        words .. ": the usage is shown"
      )
    end

    vim.cmd("LearnPlanViewer week 2")
    eq(vim.fs.basename(vim.api.nvim_buf_get_name(0)), "week-2.md", "week N still opens")
    vim.cmd("bwipeout!")
  end)

  config.week_path, config.state_file, vim.notify = real_path, real_state, real_notify
  pcall(vim.api.nvim_del_user_command, "LearnPlanViewer")
  require("bindings.usrcmds.learn_plan_viewer.statusline").reset()
  if not ok_run then
    error(err, 0)
  end
end
