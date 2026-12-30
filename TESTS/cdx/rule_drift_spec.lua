-- TESTS/cdx/rule_drift_spec.lua -- no working rule is written out twice.
--
-- The wording of a working rule lives once in the rules vault ($RULES_VAULT/rulesets/arbeit/_rules/<FAMILY>/<ID>.md).
-- CLAUDE.global.md, the prompt templates and the repo templates cite it by id (rule_refs_spec.lua) and keep only a
-- short core of their own. This spec catches the copy that creeps back: every sentence of a rule's text (from the
-- heading to `Begründung:`/`Beleg:`), normalized and at least MIN_LEN characters long, must not appear in one of those
-- files. The old long templates `templates/PROMPT/*_standalone.md` repeat the rules on purpose and are left out.
-- Without a rules vault (the CI of this config has none) the spec ends as n/a after testing its own detector.

-- Long enough that an id citation ("siehe `GIT-05`") or a short core line does not count, short enough that one
-- copied clause of a rule does. Measured 2026-11-18: at 40 the deliberate short cores of CLAUDE.global.md and the
-- templates (rule titles, "leer oder default = privater Rechner (STEVESPC)", 47 chars) start to match; at 50 only
-- real copies do.
local MIN_LEN = 50

-- Deliberate verbatim cores: { path below the config root, rule id, the one normalized sentence, reason }. An entry
-- frees exactly that sentence of that rule in that file; any other copy there stays a finding. Keep it short; every
-- entry needs a reason.
local ALLOWED = {
  {
    "docs/NOTES/CDX/templates/PROMPT/child_chats.md",
    "ORCH-01",
    "vor jeder arbeit git fetch und den worktree auf origin/main bringen, task-dateien nur aus origin/main lesen"
      .. " (git show origin/main:<pfad>), vor jedem commit erneut auf origin/main rebasen",
    "Stefan's orchestrator prompt spells out the fresh-state step on purpose; it is copied word for word into"
      .. " child briefs (chat nvim-config-orchestrator, 2026-12-07)",
  },
  {
    "docs/NOTES/CDX/CLAUDE.global.md",
    "MASCHINE-01",
    "unklar, nachfragen, bevor etwas gebaut oder gestartet wird",
    "the core of the global CLAUDE.md holds without the vault; the short form of the rule took over its wording"
      .. " (rules-vault 1979e35). Drop this entry when the shortened CLAUDE.global.md cites the id instead"
      .. " (with Stefan, 2026-12-27)",
  },
}

---@param rel string path below the config root
---@param id string
---@param sentence string
---@return boolean
local function is_allowed(rel, id, sentence)
  for _, a in ipairs(ALLOWED) do
    if a[1] == rel and a[2] == id and a[3] == sentence then
      return true
    end
  end
  return false
end

---@param s string
---@return string
local function normalize_inline(s)
  s = s:gsub("`", "")
  s = s:gsub("%*", "")
  for _, q in ipairs({ "„", "“", "”", "‚", "‘", "’", '"', "«", "»" }) do
    s = s:gsub(vim.pesc(q), "")
  end
  s = s:gsub("%s+", " ")
  return vim.trim(s):lower()
end

---One markdown line without its block markup (list bullet, numbering, heading, quote, checkbox).
---@param line string
---@return string
local function normalize_line(line)
  line = line:gsub("^%s*>%s?", "")
  line = line:gsub("^%s*#+%s+", "")
  line = line:gsub("^%s*[-+*]%s+", "")
  line = line:gsub("^%s*%d+[.)]%s+", "")
  line = line:gsub("^%[[ xX]%]%s+", "")
  return normalize_inline(line)
end

---A file as one normalized string plus the offset where each source line starts.
---@param body string
---@return string text, {[1]: integer, [2]: integer}[] starts (offset, line number)
local function flatten(body)
  local parts, starts, len = {}, {}, 0
  local n = 0
  for line in (body .. "\n"):gmatch("([^\n]*)\n") do
    n = n + 1
    local s = normalize_line(line:gsub("\r$", ""))
    if s ~= "" then
      if len > 0 then
        parts[#parts + 1] = " "
        len = len + 1
      end
      starts[#starts + 1] = { len + 1, n }
      parts[#parts + 1] = s
      len = len + #s
    end
  end
  return table.concat(parts), starts
end

---@param starts {[1]: integer, [2]: integer}[]
---@param pos integer
---@return integer
local function line_at(starts, pos)
  local line = 1
  for _, st in ipairs(starts) do
    if st[1] > pos then
      break
    end
    line = st[2]
  end
  return line
end

---The rule text of one rule file: heading title plus the body up to `Begründung:`/`Beleg:`.
---@param body string
---@return string
local function rule_text(body)
  local out, inside = {}, false
  for line in (body .. "\n"):gmatch("([^\n]*)\n") do
    line = line:gsub("\r$", "")
    if not inside then
      local title = line:match("^#+%s.-—%s*(.+)$")
      if title then
        inside = true
        out[#out + 1] = title .. "."
      end
    elseif line:match("^Begründung:") or line:match("^Beleg:") or line:match("^%-%-%-%s*$") then
      break
    else
      out[#out + 1] = line
    end
  end
  return table.concat(out, "\n")
end

---The sentences (and colon/semicolon clauses) of a rule text at least MIN_LEN long.
---@param text string
---@return string[]
local function sentences(text)
  local flat = flatten(text)
  local out = {}
  -- a delimiter ends a piece only before whitespace: `init.lua` and `z.B` stay whole; so does the last piece
  local cut = flat:gsub("([.!?;:])%s", "%1\1") .. "\1"
  for piece in cut:gmatch("([^\1]*)\1") do
    piece = vim.trim((piece:gsub("[.!?;:]$", "")))
    if #piece >= MIN_LEN then
      out[#out + 1] = piece
    end
  end
  return out
end

---@param rules {id: string, text: string}[]
---@param files {path: string, body: string}[]
---@return {path: string, line: integer, id: string, sentence: string}[]
local function find_drift(rules, files)
  local hits = {}
  for _, f in ipairs(files) do
    local text, starts = flatten(f.body)
    for _, r in ipairs(rules) do
      for _, s in ipairs(sentences(r.text)) do
        local pos = text:find(s, 1, true)
        if pos then
          hits[#hits + 1] = { path = f.path, line = line_at(starts, pos), id = r.id, sentence = s }
        end
      end
    end
  end
  return hits
end

return function(H)
  local ok, eq = H.ok, H.eq

  -- the detector itself, on a made-up rule
  local fake_rule = table.concat({
    "---",
    "id: TEST-01",
    "---",
    "",
    "#### `TEST-01` — Kurz",
    "",
    "Uncommittete Änderungen, die nicht von dir sind, nie committen, zurücksetzen,",
    "formatieren oder **stashen** (`git status` prüfen). Kurzer Satz.",
    "",
    "Begründung: diese Begründung ist lang genug, um ohne Grenze als Dublette gemeldet zu werden.",
  }, "\n")
  local fake = { { id = "TEST-01", text = rule_text(fake_rule) } }
  eq(#sentences(fake[1].text), 1, "only the long sentence counts, the reason is not rule text")
  local copied = "# Kern\n\nSiehe `TEST-01`.\n\n- Uncommittete Änderungen, die nicht von dir sind,\n"
    .. "  nie committen, zurücksetzen, formatieren oder stashen (git status prüfen).\n"
  local hits = find_drift(fake, { { path = "x.md", body = copied } })
  eq(#hits, 1, "a copied sentence is reported despite line breaks, bullet and markup")
  eq(hits[1].line, 5, "with the line where it starts")
  eq(hits[1].id, "TEST-01", "and the rule id")
  eq(
    #find_drift(fake, { { path = "y.md", body = "Siehe `TEST-01` (nie stashen).\n" } }),
    0,
    "a citation is no copy"
  )
  eq(#find_drift(fake, {
    {
      path = "z.md",
      body = "diese Begründung ist lang genug, um ohne Grenze als Dublette gemeldet zu werden",
    },
  }), 0, "the reason of a rule may be quoted")

  -- the last sentence of a rule counts even without a final period and with a dot inside a path
  local tail_rule = "#### `TEST-02` — Kurz\n\nKurzer Satz. Die Installations-Specs stehen in\n"
    .. "`lua/plugins/personal/init.lua` und nirgends sonst\n"
  local tail = { { id = "TEST-02", text = rule_text(tail_rule) } }
  eq(#sentences(tail[1].text), 1, "the unterminated last sentence is one piece")
  eq(#find_drift(tail, {
    {
      path = "t.md",
      body = "Die Installations-Specs stehen in lua/plugins/personal/init.lua und nirgends sonst.",
    },
  }), 1, "a copy of the last sentence is reported")

  -- From this file, not stdpath("config"): in a worktree that is the main checkout.
  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local cdx = root .. "/docs/NOTES/CDX"
  local prompt = cdx .. "/templates/PROMPT"

  local files = { { path = cdx .. "/CLAUDE.global.md" } }
  for name, kind in vim.fs.dir(prompt) do
    if kind == "file" and name:match("%.md$") and not name:match("_standalone%.md$") then
      files[#files + 1] = { path = prompt .. "/" .. name }
    end
  end
  for name, kind in vim.fs.dir(cdx .. "/templates") do
    if kind == "directory" and H.exists(cdx .. "/templates/" .. name .. "/CLAUDE.md") then
      files[#files + 1] = { path = cdx .. "/templates/" .. name .. "/CLAUDE.md" }
    end
  end
  -- The versioned skills load into sessions as well. Only the sources in this repo: a copy under ~/.claude is not
  -- versioned, and the wkd-lua-nvim skill has no versioned source yet (it lives only in ~/.claude/skills).
  local skills = cdx .. "/skills"
  local n_skills = 0
  for name, kind in vim.fs.dir(skills) do
    if kind == "directory" and H.exists(skills .. "/" .. name .. "/SKILL.md") then
      files[#files + 1] = { path = skills .. "/" .. name .. "/SKILL.md" }
      n_skills = n_skills + 1
    end
  end
  ok(n_skills >= 2, "the versioned skills (wkd-commit-review, wkd-roadmap-review) are checked")
  for _, f in ipairs(files) do
    f.body = H.read(f.path)
    ok(f.body ~= nil, "readable: " .. f.path)
  end
  ok(
    #files >= 12,
    "CLAUDE.global.md, the prompt templates, the repo templates and the skills are checked"
  )

  -- `testing ci commit` (the check before a push) skips a commit of only markdown as DOCS-ONLY and passes a spec only
  -- the variables of `env_allow`: every file read here must match a glob of `ci_commit.docs_as_code`, and
  -- RULES_VAULT must be allowed, or a copied rule goes out unchecked (.testing.lua). Runs without a rules vault too.
  local project = dofile(root .. "/.testing.lua")
  local globs = type(project.ci_commit) == "table" and project.ci_commit.docs_as_code or {}
  for _, f in ipairs(files) do
    local rel = f.path:sub(#root + 2)
    local covered = false
    for _, glob in ipairs(globs) do
      covered = covered or vim.glob.to_lpeg(glob):match(rel) ~= nil
    end
    ok(
      covered,
      "a commit of " .. rel .. " is checked by ci commit (ci_commit.docs_as_code in .testing.lua)"
    )
  end
  ok(
    vim.tbl_contains(project.env_allow or {}, "RULES_VAULT"),
    "ci commit passes RULES_VAULT to this spec (env_allow in .testing.lua)"
  )

  local vault = vim.env.RULES_VAULT
  if not vault or vault == "" or vim.fn.isdirectory(vault .. "/rulesets/arbeit/_rules") ~= 1 then
    print("n/a  no rules vault ($RULES_VAULT) here: no rule text to compare against")
    return
  end
  local dir = vim.fs.normalize(vault) .. "/rulesets/arbeit/_rules"
  local rules = {}
  for fam, kind in vim.fs.dir(dir) do
    if kind == "directory" then
      for name, k in vim.fs.dir(dir .. "/" .. fam) do
        local id = k == "file" and name:match("^(%u+%-%d+)%.md$")
        if id then
          rules[#rules + 1] =
            { id = id, text = rule_text(H.read(dir .. "/" .. fam .. "/" .. name) or "") }
        end
      end
    end
  end
  ok(#rules >= 50, "the rules of the vault are read")
  local counted = 0
  for _, r in ipairs(rules) do
    counted = counted + #sentences(r.text)
  end
  ok(counted >= #rules, "the rules yield sentences to compare")

  -- positive test on the real data: a sentence of GIT-05 slipped into a copy of CLAUDE.global.md is reported
  local git05
  for _, r in ipairs(rules) do
    git05 = r.id == "GIT-05" and r or git05
  end
  ok(git05, "GIT-05 is in the vault")
  local planted = sentences(git05.text)[1]
  local skill = files[#files]
  ok(skill.path:match("/skills/[^/]+/SKILL%.md$"), "the last checked file is a skill")
  for _, f in ipairs({ files[1], skill }) do
    local copy = { path = f.path, body = f.body .. "\n- " .. planted .. ".\n" }
    local seen = false
    for _, h in ipairs(find_drift({ git05 }, { copy })) do
      seen = seen or h.id == "GIT-05"
    end
    ok(seen, "a planted copy of GIT-05 is reported in " .. f.path:sub(#root + 2))
  end

  -- every ALLOWED entry is narrow: its sentence is still in the rule, and another sentence of the same rule (or
  -- another rule) planted into the same file is reported
  for _, a in ipairs(ALLOWED) do
    local rule
    for _, r in ipairs(rules) do
      rule = r.id == a[2] and r or rule
    end
    ok(rule, "ALLOWED names a rule of the vault: " .. a[2])
    local others = {}
    local freed = false
    for _, s in ipairs(sentences(rule.text)) do
      freed = freed or s == a[3]
      if s ~= a[3] then
        others[#others + 1] = s
      end
    end
    ok(freed, "the freed sentence is still in " .. a[2] .. " (else drop the entry)")
    local body = H.read(root .. "/" .. a[1]) or ""
    for _, extra in ipairs({ others[1] or planted, planted }) do
      local copy = { path = root .. "/" .. a[1], body = body .. "\n- " .. extra .. ".\n" }
      local seen = false
      for _, h in ipairs(find_drift({ rule, git05 }, { copy })) do
        seen = seen or not is_allowed(a[1], h.id, h.sentence)
      end
      ok(seen, "a further copy in " .. a[1] .. " is still reported: " .. extra)
    end
  end

  local report = {}
  for _, h in ipairs(find_drift(rules, files)) do
    if not is_allowed(h.path:sub(#root + 2), h.id, h.sentence) then
      report[#report + 1] = ("%s:%d copies %s: %s"):format(
        h.path:sub(#root + 2),
        h.line,
        h.id,
        h.sentence
      )
    end
  end
  ok(#report == 0, "rule text is cited by id, not copied:\n" .. table.concat(report, "\n"))
end
