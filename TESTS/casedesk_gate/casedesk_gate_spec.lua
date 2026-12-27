-- TESTS/casedesk_gate/casedesk_gate_spec.lua -- casedesk.nvim is for the workstation only: its spec is off anywhere else (no
-- `:Case` tree, no SLA watcher) and language.nvim's config does not ask for its word lists there.
-- The workstation is simulated by replacing `require("machine").is`.

-- The spec stubs `machine.is` on purpose.
---@diagnostic disable: duplicate-set-field

local root = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))))

---@param category string
---@param repo string
---@return table
local function spec_of(category, repo)
  for _, spec in ipairs(dofile(("%s/lua/plugins/personal/specs/%s.lua"):format(root, category))) do
    if type(spec) == "table" and spec[1] == repo then
      return spec
    end
  end
  error("no spec for " .. repo)
end

return function(H)
  local eq = H.eq
  local machine = require("machine")
  local saved = {
    is = machine.is,
    language = package.loaded["language"],
    words = package.loaded["casedesk.spell_wordlists"],
    lazy = package.loaded["lazy"],
    lazy_config = package.loaded["lazy.core.config"],
    preload = package.preload["casedesk.spell_wordlists"],
  }

  local run_ok, err = pcall(function()
    local role
    machine.is = function(name)
      return name == role
    end

    local got
    package.loaded["language"] = {
      setup = function(opts)
        got = opts
      end,
    }

    role = "default"
    eq(
      spec_of("project", "WKDSteve/casedesk.nvim").enabled,
      false,
      "casedesk is off outside the workstation"
    )
    package.loaded["casedesk.spell_wordlists"] = nil
    package.preload["casedesk.spell_wordlists"] = function()
      error("casedesk.nvim is not there")
    end
    spec_of("edit", "WKDSteve/language.nvim").config()
    eq(got.spell.extra_wordlists, {}, "language.nvim asks for no casedesk word list")

    -- the bindings-check sheet must get past casedesk where the plugin is not in lazy's list at all
    local sheet = dofile(root .. "/TESTS/sheets/bindings-check.sheet.lua")
    package.loaded["lazy.core.config"] = { plugins = {} }
    package.loaded["lazy"] = {
      load = function()
        error("lazy has no such plugin")
      end,
    }
    local waited = false
    for _, step in ipairs(sheet.steps) do
      if type(step.lua) == "string" and step.lua:find("casedesk", 1, true) then
        assert(loadstring(step.lua))()
      end
      if type(step.wait) == "string" and step.wait:find("casedesk", 1, true) then
        waited = true
        eq(
          assert(loadstring("return " .. step.wait))(),
          true,
          "the sheet does not wait for a disabled casedesk"
        )
      end
    end
    eq(waited, true, "the sheet still has its casedesk step")

    role = "workstation"
    eq(
      spec_of("project", "WKDSteve/casedesk.nvim").enabled,
      true,
      "casedesk is on at the workstation"
    )
    package.preload["casedesk.spell_wordlists"] = function()
      return { tosca = { "Tosca" } }
    end
    spec_of("edit", "WKDSteve/language.nvim").config()
    eq(
      got.spell.extra_wordlists,
      { tosca = { "Tosca" } },
      "... and its word lists are passed on there"
    )
  end)

  machine.is = saved.is
  package.loaded["language"] = saved.language
  package.loaded["casedesk.spell_wordlists"] = saved.words
  package.loaded["lazy"], package.loaded["lazy.core.config"] = saved.lazy, saved.lazy_config
  package.preload["casedesk.spell_wordlists"] = saved.preload
  if not run_ok then
    error(err, 0)
  end
end
