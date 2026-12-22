-- TESTS/cdx/rule_bundles_vault_spec.lua -- the real bundles of docs/NOTES/CDX/templates/RULES against the real
-- rules-vault ($RULES_VAULT, read through origin/main as `:Cdx rules` reads it, without a fetch):
--
--   1. every token of every bundle resolves, so a renamed or removed rule turns this spec red instead of leaving a
--      bundle silently out of date; each bundle assembles in both forms;
--   2. the brief form is the one rules.nvim writes into kontext/*.md: the port in bindings.usrcmds.cdx.rules gives the
--      same lines (or fails the same way) as rules.nvim's catalog.brief_lines for every rule of every ruleset.
--
-- Both need the vault (and 2. rules.nvim): without them the case ends with n/a.

return function(H)
  local ok, eq = H.ok, H.eq

  -- From this file, not stdpath("config"): in a worktree that is the main checkout.
  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local dir = root .. "/docs/NOTES/CDX/templates/RULES"
  ok(vim.fn.isdirectory(dir) == 1, "the bundle folder exists: " .. dir)
  ok(H.exists(dir .. "/README.md"), "the folder has a README")

  package.loaded["bindings.usrcmds.cdx.rules"] = nil
  local rules = require("bindings.usrcmds.cdx.rules")
  rules.git_timeout_ms = 60000 -- what is read counts here, not how fast (rule_bundles_spec.lua, PATIENT_MS)

  local files = {}
  for name, kind in vim.fs.dir(dir) do
    if kind == "file" and name:match("%.md$") and name ~= "README.md" then
      files[#files + 1] = name
    end
  end
  table.sort(files)
  ok(#files >= 15, "the bundles are there: " .. #files)

  -- every bundle is named in the README, with its occasion
  local readme = H.read(dir .. "/README.md") or ""
  for _, name in ipairs(files) do
    local stem = name:gsub("%.md$", "")
    ok(readme:find("`" .. stem .. "`", 1, true), "the README names " .. stem)
  end

  local vault_root = vim.env.RULES_VAULT
  if not vault_root or vault_root == "" or vim.fn.isdirectory(vault_root) ~= 1 then
    print(
      "n/a  $RULES_VAULT not set or missing: the bundles are not checked against the rules-vault"
    )
    package.loaded["bindings.usrcmds.cdx.rules"] = nil
    return
  end

  -- 1. every bundle resolves and assembles
  for _, name in ipairs(files) do
    local bundle, perr = rules.parse_bundle(dir .. "/" .. name)
    ok(bundle, name .. " parses: " .. tostring(perr))
    for _, full in ipairs({ false, true }) do
      local res, aerr = rules.assemble(bundle, { fetch = false, full = full })
      ok(res, ("%s assembles (%s): %s"):format(name, full and "full" or "brief", tostring(aerr)))
      ok(res.count > 0 or res.text:find("Regelwerk", 1, true), name .. " has rules")
    end
  end

  -- 2. the port of the brief form against rules.nvim
  local rules_nvim
  for _, cand in ipairs({
    vim.env.REPOS_DIR and (vim.env.REPOS_DIR .. "/rules.nvim") or "",
    vim.fn.stdpath("data") .. "/lazy/rules.nvim",
  }) do
    if cand ~= "" and vim.fn.isdirectory(cand .. "/lua/rules/engine") == 1 then
      rules_nvim = cand
      break
    end
  end
  if not rules_nvim then
    print("n/a  rules.nvim not found: the brief form is not compared with catalog.brief_lines")
    package.loaded["bindings.usrcmds.cdx.rules"] = nil
    return
  end
  vim.opt.rtp:append(rules_nvim)
  local parser = require("rules.engine.parser")
  local catalog = require("rules.engine.catalog")

  local vault = assert(rules.open_vault({ root = vault_root, fetch = false }))
  local ids, rels = {}, {}
  for family, list in pairs(vault.family_rules) do
    for _, r in ipairs(list) do
      ids[#ids + 1] = r.id
      rels[#rels + 1] = ("rulesets/%s/_rules/%s/%s.md"):format(
        vault.family_ruleset[family],
        family,
        r.id
      )
    end
  end
  local texts = assert(vault.read(rels))
  local compared, briefless = 0, 0
  for i, rel in ipairs(rels) do
    local mine = assert(rules.parse_rule_text(rel, texts[rel], ids[i]))
    local theirs_file, errs = parser.split_text(rel, texts[rel])
    ok(theirs_file, rel .. " parses in rules.nvim: " .. table.concat(errs or {}, "; "))
    local a = rules.brief_lines(mine)
    local b = catalog.brief_lines(theirs_file)
    eq(a, b, rel .. ": the brief form is the one of rules.nvim")
    compared = compared + 1
    if not a then
      briefless = briefless + 1
    end
  end
  ok(compared > 100, "the whole vault was compared: " .. compared)
  ok(briefless < compared, "most rules have a brief form")

  package.loaded["bindings.usrcmds.cdx.rules"] = nil
end
