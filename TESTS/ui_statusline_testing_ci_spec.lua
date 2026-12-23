-- TESTS/ui_statusline_testing_ci_spec.lua -- the statusline modules of testing.nvim (config/ui_statusline/variant.lua),
-- `testing_ci` (testing.ci.editor, the last pipeline) and `testing_run` (ui.nvim's testing_verdict, the last test run):
-- empty while testing.nvim is not loaded (a require would make lazy.nvim load the plugin at the first redraw),
-- afterwards the text of the component in the module's highlight, a `%` escaped for the statusline, and an
-- error of the component never reaches the statusline.

-- The spec puts stand-ins into package.loaded on purpose (restored at the end).
---@diagnostic disable: duplicate-set-field

return function(H)
  local eq = H.eq
  local saved = {
    testing = package.loaded["testing"],
    editor = package.loaded["testing.ci.editor"],
    statusline = package.loaded["testing.statusline"],
    verdict = package.loaded["ui.statusline.modules.testing_verdict"],
  }

  -- the variant loads ui.nvim's modules when it is required: stand-ins for exactly those it names, so the spec needs
  -- no ui.nvim checkout (read from the file, not listed here twice)
  local variant_path =
    vim.api.nvim_get_runtime_file("lua/config/ui_statusline/variant.lua", false)[1]
  local stubbed = {}
  for line in io.lines(variant_path) do
    local name = line:match('lazy%.require%("([^"]+)"%)')
    if name and package.loaded[name] == nil then
      package.loaded[name] = setmetatable({}, {
        __index = function()
          return function()
            return ""
          end
        end,
        __call = function()
          return ""
        end,
      })
      stubbed[#stubbed + 1] = name
    end
  end
  package.loaded["config.ui_statusline.variant"] = nil

  local cases = {
    { module = "testing_ci", source = "testing.ci.editor", text = "ci: ✓ full @abc1234" },
  }
  local good, failure = pcall(function()
    local statusline = require("config.ui_statusline.variant").ui.statusline
    for _, c in ipairs(cases) do
      local mod = statusline.modules[c.module]
      eq(type(mod), "function", c.module .. " is a module")
      eq(vim.tbl_contains(statusline.order, c.module), true, c.module .. " is in the order")
      local asked = 0
      package.loaded[c.source] = {
        statusline = function()
          asked = asked + 1
          return c.text
        end,
      }
      package.loaded["testing"] = nil
      eq(mod(), "", c.module .. ": testing.nvim not loaded: empty")
      eq(asked, 0, c.module .. ": ... and the component is not asked")

      package.loaded["testing"] = {}
      eq(mod(), " %#St_Lsp#" .. c.text, c.module .. ": loaded: the text in the module's highlight")
      package.loaded[c.source].statusline = function()
        return "x: ✗ 100%"
      end
      eq(mod(), " %#St_Lsp#x: ✗ 100%%", c.module .. ": a % is escaped for the statusline")
      package.loaded[c.source].statusline = function()
        return ""
      end
      eq(mod(), "", c.module .. ": nothing to say: empty, no highlight")
      package.loaded[c.source].statusline = function()
        error("boom")
      end
      eq(mod(), "", c.module .. ": an error of the component: empty")
    end

    -- `testing_run` takes its text from ui.nvim's testing_verdict (it draws again on User TestingRunDone)
    local run = statusline.modules.testing_run
    local verdict = "ui.statusline.modules.testing_verdict"
    eq(type(run), "function", "testing_run is a module")
    eq(vim.tbl_contains(statusline.order, "testing_run"), true, "testing_run is in the order")
    package.loaded[verdict] = function()
      return "test: ✓ 42 watch"
    end
    eq(
      run(),
      " %#St_Lsp#test: ✓ 42 watch",
      "testing_run: the text of testing_verdict in the module's highlight"
    )
    package.loaded[verdict] = function()
      return "x: ✗ 100%%"
    end
    eq(
      run(),
      " %#St_Lsp#x: ✗ 100%%",
      "testing_run: the % is escaped by testing_verdict, not twice"
    )
    package.loaded[verdict] = function()
      return ""
    end
    eq(run(), "", "testing_run: nothing to say: empty, no highlight")
    package.loaded[verdict] = function()
      error("boom")
    end
    eq(run(), "", "testing_run: an error of the module: empty")
    package.loaded[verdict] = nil
    package.preload[verdict] = function()
      error("module '" .. verdict .. "' not found")
    end
    eq(run(), "", "testing_run: a ui.nvim without testing_verdict: empty, nothing throws")
  end)

  package.loaded["testing"] = saved.testing
  package.loaded["testing.ci.editor"] = saved.editor
  package.loaded["testing.statusline"] = saved.statusline
  package.preload["ui.statusline.modules.testing_verdict"] = nil
  package.loaded["ui.statusline.modules.testing_verdict"] = saved.verdict
  for _, name in ipairs(stubbed) do
    package.loaded[name] = nil
  end
  package.loaded["config.ui_statusline.variant"] = nil
  if not good then
    error(failure, 0)
  end
end
