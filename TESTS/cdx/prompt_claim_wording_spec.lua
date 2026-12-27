-- TESTS/cdx/prompt_claim_wording_spec.lua -- the PROMPT templates describe `claim` as the tasks CLI does: it writes only
-- `.claims/` (list shows the task as doing), it never sets `status=doing` itself.

return function(H)
  local ok = H.ok

  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local dir = root .. "/docs/NOTES/CDX/templates/PROMPT"

  local checked = 0
  for name, kind in vim.fs.dir(dir) do
    if kind == "file" and name:sub(-3) == ".md" then
      local lines = vim.fn.readfile(dir .. "/" .. name)
      for _, line in ipairs(lines) do
        -- the long form names `claim <area>/<slug>`, the short form of TASKS-06 `claim <id>`
        if line:find("`claim <area>/<slug>", 1, true) or line:find("`claim <id>", 1, true) then
          checked = checked + 1
          ok(
            not line:find("setzt `status=doing`", 1, true),
            name .. ": claim does not set status=doing"
          )
          ok(
            line:find(".claims/", 1, true) ~= nil
              or line:find("weder Datei noch Status", 1, true) ~= nil,
            name .. ": claim says what it writes"
          )
        end
      end
    end
  end
  -- The wording of TASKS-06 comes from the rules vault and is carried by the three generated standalone prompts that
  -- hold the tasks rules (Base, base_workstation, tasks; gen-standalone-prompts.js): three hits, the detector is alive.
  ok(checked >= 3, "the claim steps of the three generated prompts were seen, got " .. checked)
end
