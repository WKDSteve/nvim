-- TESTS/cdx/rule_bundles_spec.lua -- `:Cdx rules <bundle> [--full]` and `:Cdx open rules <bundle>` against a fake
-- rules-vault: resolving the tokens of a bundle (family, ID, range, ruleset pointer), the order and the dedupe, the
-- brief and the full form, a rule without a brief form, every error that must copy nothing, reading a git clone
-- through `origin/main` (not its working tree), and the completion of the names.

-- How long the spec lets one git call take, in ms. `testing ci commit` runs the suite at a low priority, and next to
-- busy programs of normal priority Windows lets such a process wait for seconds: measured 2026-12-22 on STEVESPC (CPU
-- 100 %), a read took 0.1 s in the median at both priorities, at most 0.3 s at normal and up to 11 s at low priority.
-- The 10 s an editor waits (`rules.git_timeout_ms`) then ended the spec although nothing hung.
local PATIENT_MS = 60000

---@param H table  the assertion helper
---@param undo fun(fn: fun())  registers what puts one replaced thing back
local function checks(H, undo)
  local ok, eq, has, lacks = H.ok, H.eq, H.has, H.lacks

  -- ── a config folder with a RULES folder ──────────────────────────────────
  local config = H.tmpdir()
  local bundles = config .. "/docs/NOTES/CDX/templates/RULES"
  local function bundle(name, body)
    H.write(bundles .. "/" .. name .. ".md", body)
  end
  bundle(
    "newChat",
    table.concat({
      "# newChat",
      "",
      "Every new session:",
      "the core.",
      "",
      "## Regeln",
      "",
      "- `GIT-02` -- first, on purpose",
      "- `ALLG` -- the whole family",
      "- `GIT-01..03` -- GIT-02 again: used once",
      "- `ruleset:web`",
      "",
      "## Notes",
      "",
      "- `GIT-03` is not a rule item here: outside `## Regeln`",
    }, "\n")
  )
  bundle("webUi", "# webUi\n\nWeb work.\n\n## Regeln\n\n- `BASE-01`\n- `GIT-01..GIT-01`\n")
  bundle("README", "# RULES\n\nThe folder.\n\n## Regeln\n\n- `ALLG`\n")
  vim.fn.mkdir(bundles .. "/sub.md", "p")

  local stdpath = vim.fn.stdpath
  undo(function()
    vim.fn.stdpath = stdpath
  end)
  ---@diagnostic disable-next-line: duplicate-set-field -- the spec stubs stdpath on purpose (restored below)
  vim.fn.stdpath = function(what)
    if what == "config" then
      return config
    end
    return stdpath(what)
  end

  -- ── a fake vault ─────────────────────────────────────────────────────────
  local vault = vim.fs.normalize(H.tmpdir())
  local function rule(ruleset, id, title, opts)
    opts = opts or {}
    local family = id:match("^(.-)%-%d+$")
    H.write(
      ("%s/rulesets/%s/_rules/%s/%s.md"):format(vault, ruleset, family, id),
      table.concat({
        "---",
        "id: " .. (opts.fm_id or id),
        "severity: critical",
        "family: " .. family,
        "---",
        "",
        ("#### `%s` — %s"):format(id, title),
        "",
        opts.text or ("Rule text of " .. id),
        "continues here.",
        "",
        "- a list item",
        "",
        "Begründung: why " .. id .. ".",
        "",
        "Beleg: here.",
        "",
        "---",
        "",
      }, "\n")
    )
  end
  rule("arbeit", "ALLG-01", "One")
  rule("arbeit", "ALLG-02", "Two")
  rule("arbeit", "ALLG-10", "Ten")
  rule("arbeit", "GIT-01", "Land")
  rule("arbeit", "GIT-02", "No co-author")
  rule("arbeit", "GIT-03", "Signed")
  rule("web", "BASE-01", "Target", { text = "Pick a target:\n\n```json\n{}\n```\n\nand keep it" })
  H.write(vault .. "/rulesets/arbeit/regeln/ALL.md", "# all\n")
  H.write(vault .. "/rulesets/web/regeln/WEB.md", "# web\n")
  H.write(vault .. "/rulesets/web/_rules/BASE/notes.txt", "not a rule\n")

  -- capture the clipboard and the messages; the module binds both at load, so load it again
  local copied
  local copy_was = package.loaded["lib.nvim.cross.copy_to_clipboard"]
  undo(function()
    package.loaded["lib.nvim.cross.copy_to_clipboard"] = copy_was
    package.loaded["bindings.usrcmds.cdx"] = nil
    package.loaded["bindings.usrcmds.cdx.rules"] = nil
  end)
  ---@diagnostic disable-next-line: duplicate-set-field -- replaces the loaded module on purpose (restored below)
  package.loaded["lib.nvim.cross.copy_to_clipboard"] = function(text)
    copied = text
    return true
  end
  package.loaded["bindings.usrcmds.cdx"] = nil
  package.loaded["bindings.usrcmds.cdx.rules"] = nil
  local notes = {}
  local notify_was = vim.notify
  undo(function()
    vim.notify = notify_was
  end)
  vim.notify = function(msg, level)
    notes[#notes + 1] = { msg = msg, level = level }
  end
  local env_was = vim.env.RULES_VAULT
  undo(function()
    vim.env.RULES_VAULT = env_was
  end)
  vim.env.RULES_VAULT = vault

  local cdx = require("bindings.usrcmds.cdx")
  local rules = require("bindings.usrcmds.cdx.rules")
  rules.git_timeout_ms = PATIENT_MS
  cdx.enable()

  -- ── names ────────────────────────────────────────────────────────────────
  eq(rules.names(), { "newChat", "webUi" }, "every .md but the README, no folder")
  eq(rules.resolve("NEWCHAT"), "newChat.md", "any case")
  local none, rerr = rules.resolve("nope")
  ok(
    none == nil and (rerr or ""):find("have: newChat, webUi", 1, true),
    "an unknown name lists what there is"
  )

  -- ── the bundle file ──────────────────────────────────────────────────────
  local b = assert(rules.parse_bundle(bundles .. "/newChat.md"))
  eq(b.occasion, "Every new session: the core.", "the paragraph under the title, joined")
  eq(
    vim.tbl_map(function(t)
      return t.token
    end, b.tokens),
    { "GIT-02", "ALLG", "GIT-01..03", "ruleset:web" },
    "only the items of ## Regeln"
  )

  -- ── assemble: order, dedupe, brief form ──────────────────────────────────
  local res = assert(rules.assemble(b, { fetch = false }))
  eq(res.count, 6, "GIT-02 counts once")
  local text = res.text
  local order = {}
  for id in text:gmatch("\n%- `(%u+%-%d+)`") do
    order[#order + 1] = id
  end
  eq(
    order,
    { "GIT-02", "ALLG-01", "ALLG-02", "ALLG-10", "GIT-01", "GIT-03" },
    "bundle order, numbers sorted as numbers"
  )
  has(text, "# Regeln: newChat")
  has(text, "Every new session: the core.")
  has(
    text,
    "- `ALLG-01` **One**: Rule text of ALLG-01 continues here.\n  - a list item",
    "the brief form"
  )
  lacks(text, "why GIT-02", "the brief form stops before the reason")
  has(text, "Kurzform", "the head says which form")
  has(
    text,
    "- Regelwerk `web` (1 Regeln; Familien BASE 1)",
    "the pointer, not the rules of the ruleset"
  )
  has(text, "`$RULES_VAULT/rulesets/web/regeln/WEB.md`")
  lacks(text, "Rule text of BASE-01", "the pointed-to ruleset's rules stay out")
  has(text, "`rulesets/arbeit`, `rulesets/web`", "the head names the rulesets")
  lacks(text, "Stand `origin/main`", "a plain folder has no ref")

  -- ── full form ────────────────────────────────────────────────────────────
  local full = assert(rules.assemble(b, { fetch = false, full = true })).text
  has(
    full,
    "#### `GIT-02` — No co-author\n\nRule text of GIT-02\ncontinues here.",
    "the rule file as it reads"
  )
  has(full, "Begründung: why GIT-02.", "with the reason")
  has(full, "Beleg: here.", "and the evidence")
  lacks(full, "\n---\n", "without the closing separator line")
  ok(full:find("GIT-02", 1, true) < full:find("ALLG-01", 1, true), "the same order")

  -- ── a rule without a brief form comes in full and is named ───────────────
  local w =
    assert(rules.assemble(assert(rules.parse_bundle(bundles .. "/webUi.md")), { fetch = false }))
  eq(w.count, 2)
  has(w.text, "Im Wortlaut, weil ohne Kurzform: `BASE-01`.", "the head names it")
  has(w.text, "```json", "its text is complete")
  has(w.text, "- `GIT-01` **Land**:", "the others stay brief")

  -- ── an example in a fenced block of a bundle is text, not a rule item ────
  bundle(
    "fenced",
    "# fenced\n\nX.\n\n## Regeln\n\n- `GIT-01`\n\n```markdown\n## Regeln\n\n- `NOPE`\n- no token\n```\n"
  )
  local fb, ferr = rules.parse_bundle(bundles .. "/fenced.md")
  ok(fb, "a fenced example does not break the bundle: " .. tostring(ferr))
  eq(fb and #fb.tokens, 1, "only the item outside the fence")
  vim.uv.fs_unlink(bundles .. "/fenced.md")

  -- ── errors: never a shorter text ─────────────────────────────────────────
  local function fails(body, needle, what)
    bundle("broken", body)
    local parsed, perr = rules.parse_bundle(bundles .. "/broken.md")
    local out, aerr
    if parsed then
      out, aerr = rules.assemble(parsed, { fetch = false })
    end
    eq(out, nil, what .. ": no text")
    has(perr or aerr or "", needle, what)
  end
  fails("# broken\n\nX.\n\n## Regeln\n\n- `NOPE`\n", "no family NOPE", "an unknown family")
  fails("# broken\n\nX.\n\n## Regeln\n\n- `GIT-01..05`\n", "no rule GIT-04", "a gap in a range")
  fails("# broken\n\nX.\n\n## Regeln\n\n- `GIT-07`\n", "no rule GIT-07", "a missing rule")
  fails(
    "# broken\n\nX.\n\n## Regeln\n\n- `ruleset:lua`\n",
    "no ruleset 'lua'",
    "an unknown ruleset"
  )
  fails(
    "# broken\n\nX.\n\n## Regeln\n\n- GIT-01 without ticks\n",
    "starts with no `token`",
    "an item without a token"
  )
  fails(
    "# broken\n\nX.\n\n## Regeln\n\n- `git-01`\n",
    "not a rule token",
    "a token of no known shape"
  )
  fails("# broken\n\nX.\n\n## Regeln\n\n- `GIT-03..01`\n", "runs backwards", "a backwards range")
  fails(
    "# broken\n\nX.\n\n## Regeln\n\n- `GIT-01..ALLG-02`\n",
    "spans two families",
    "a range over two families"
  )
  fails("# broken\n\nX.\n", "no `## Regeln` section", "no rules section")
  fails(
    "# broken\n\nX.\n\n## Regeln\n\nnothing listed\n",
    "lists no rule",
    "an empty rules section"
  )
  fails("# broken\n\n## Regeln\n\n- `ALLG`\n", "names the occasion", "no occasion")
  rule("arbeit", "GIT-03", "Signed", { fm_id = "GIT-33" })
  fails(
    "# broken\n\nX.\n\n## Regeln\n\n- `GIT-03`\n",
    "frontmatter id GIT-33 is not GIT-03",
    "a file of another id"
  )
  rule("arbeit", "GIT-03", "Signed")
  -- a family in two rulesets fails only the bundle that names it
  rule("web", "GIT-09", "Elsewhere")
  fails(
    "# broken\n\nX.\n\n## Regeln\n\n- `GIT-01`\n",
    "family GIT is in two rulesets",
    "a family in two rulesets"
  )
  bundle("broken", "# broken\n\nX.\n\n## Regeln\n\n- `ALLG`\n")
  local other_family =
    rules.assemble(assert(rules.parse_bundle(bundles .. "/broken.md")), { fetch = false })
  ok(other_family and other_family.count == 3, "a bundle without that family still assembles")
  vim.uv.fs_unlink(("%s/rulesets/web/_rules/GIT/GIT-09.md"):format(vault))
  vim.uv.fs_rmdir(("%s/rulesets/web/_rules/GIT"):format(vault))
  vim.uv.fs_unlink(bundles .. "/broken.md")

  vim.env.RULES_VAULT = ""
  local unset, uerr = rules.assemble(b, { fetch = false })
  ok(unset == nil and (uerr or ""):find("$RULES_VAULT is not set", 1, true), "no $RULES_VAULT")
  vim.env.RULES_VAULT = vault .. "/missing"
  local gone, gerr = rules.assemble(b, { fetch = false })
  ok(gone == nil and (gerr or ""):find("no folder", 1, true), "a $RULES_VAULT that is not there")
  vim.env.RULES_VAULT = vault

  -- ── the command line ─────────────────────────────────────────────────────
  eq(
    vim.fn.getcompletion("Cdx rules ", "cmdline"),
    { "newChat", "webUi" },
    "<Tab> offers the bundles"
  )
  eq(vim.fn.getcompletion("Cdx rules w", "cmdline"), { "webUi" }, "and narrows by prefix")
  eq(vim.fn.getcompletion("Cdx rules N", "cmdline"), { "newChat" }, "in any case")
  eq(
    vim.fn.getcompletion("Cdx open rules ", "cmdline"),
    { "newChat", "webUi" },
    "open rules completes too"
  )

  copied = nil
  vim.cmd("Cdx rules newChat")
  eq(copied, text, "the route copies the brief form")
  vim.cmd("Cdx rules newchat --full")
  eq(copied, full, "--full copies the full text")

  copied, notes = nil, {}
  vim.env.RULES_VAULT = ""
  vim.cmd("Cdx rules newChat")
  eq(copied, nil, "an error copies nothing")
  has(notes[#notes].msg, "$RULES_VAULT is not set")
  vim.env.RULES_VAULT = vault

  copied = nil
  local keep = vim.api.nvim_get_current_buf()
  vim.cmd("silent! Cdx rules nope")
  eq(copied, nil, "an unknown bundle copies nothing")
  vim.cmd("silent! Cdx open rules nope")
  eq(vim.api.nvim_get_current_buf(), keep, "and opens nothing")

  vim.cmd("Cdx open rules WEBUI")
  eq(
    vim.fs.normalize(vim.api.nvim_buf_get_name(0)),
    vim.fs.normalize(bundles .. "/webUi.md"),
    "open rules opens the bundle file itself"
  )
  eq(vim.bo.buftype, "", "a normal file buffer")
  eq(copied, nil, "open rules leaves the clipboard alone")
  vim.cmd("enew")
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_get_name(buf):find("RULES", 1, true) then
      pcall(vim.api.nvim_buf_delete, buf, { force = true })
    end
  end

  -- ── a git clone is read through origin/main, after a fetch ───────────────
  if vim.fn.executable("git") == 1 then
    local base = vim.fs.normalize(H.tmpdir())
    local gitcfg = base .. "/gitconfig"
    H.write(gitcfg, "")
    local git_env = {
      GIT_CONFIG_GLOBAL = gitcfg,
      GIT_CONFIG_NOSYSTEM = "1",
      GIT_AUTHOR_NAME = "t",
      GIT_AUTHOR_EMAIL = "t@example.invalid",
      GIT_COMMITTER_NAME = "t",
      GIT_COMMITTER_EMAIL = "t@example.invalid",
    }
    -- the module's own git calls inherit the process environment
    local saved = {}
    undo(function()
      for k in pairs(git_env) do
        vim.env[k] = saved[k]
      end
    end)
    for k, v in pairs(git_env) do
      saved[k] = vim.env[k]
      vim.env[k] = v
    end
    local function git(cwd, ...)
      local r = vim.system({ "git", ... }, { cwd = cwd, text = true }):wait()
      eq(
        r.code,
        0,
        "git " .. table.concat({ ... }, " ") .. ": " .. (r.stdout or "") .. (r.stderr or "")
      )
    end
    git(vault, "init", "-q", "-b", "main")
    git(vault, "add", "-A")
    git(vault, "commit", "-q", "-m", "rules")
    git(base, "clone", "-q", "--bare", vault, base .. "/remote.git")
    git(base, "clone", "-q", base .. "/remote.git", base .. "/clone")
    local clone = base .. "/clone"

    -- the working tree of the shared checkout is never pulled: it may lag behind or carry edits
    H.write(clone .. "/rulesets/arbeit/_rules/GIT/GIT-01.md", "garbage\n")
    vim.uv.fs_unlink(clone .. "/rulesets/arbeit/_rules/GIT/GIT-03.md")
    local g = assert(rules.assemble(b, { root = clone, fetch = false }))
    eq(g.count, 6, "every rule, from the ref")
    has(g.text, "- `GIT-01` **Land**:", "not the working tree's edit")
    has(g.text, "- `GIT-03` **Signed**:", "not the working tree's deletion")
    has(g.text, "Stand `origin/main`", "the head names the ref")

    -- a new rule on the remote arrives through the fetch
    rule("arbeit", "GIT-04", "Never push")
    git(vault, "add", "-A")
    git(vault, "commit", "-q", "-m", "GIT-04")
    git(vault, "push", "-q", base .. "/remote.git", "main")
    bundle("gitFour", "# gitFour\n\nX.\n\n## Regeln\n\n- `GIT-04`\n")
    local four = assert(rules.parse_bundle(bundles .. "/gitFour.md"))
    local stale, serr = rules.assemble(four, { root = clone, fetch = false })
    ok(
      stale == nil and (serr or ""):find("no rule GIT-04", 1, true),
      "without a fetch the ref is the old one"
    )
    local fresh = assert(rules.assemble(four, { root = clone, fetch_timeout = PATIENT_MS }))
    has(fresh.text, "- `GIT-04` **Never push**:", "the fetch brings the new rule")
    eq(fresh.warnings, {}, "a fetch that works warns about nothing")

    -- a fetch that fails only warns
    git(clone, "remote", "set-url", "origin", base .. "/nowhere.git")
    local offline = assert(rules.assemble(four, { root = clone, fetch_timeout = PATIENT_MS }))
    has(offline.warnings[1] or "", "git fetch", "a failed fetch is a warning")
    has(offline.text, "GIT-04", "and the ref is read as it is")
    vim.uv.fs_unlink(bundles .. "/gitFour.md")

    -- a slow fetch is waited for, never killed, and never asks for credentials:
    -- a stand-in for git records the environment of its fetch, waits until the
    -- spec lets it go (`release`; not for a fixed time, which a busy machine
    -- outlasts) and then leaves a mark; every other call goes to the real git
    local marks = base .. "/marks"
    vim.fn.mkdir(marks, "p")
    local function release()
      if vim.uv.fs_stat(marks) then
        H.write(marks .. "/go", "")
      end
    end
    undo(release) -- no fetch outlives a spec that stops half-way
    local fake = base .. "/fake-git.lua"
    H.write(
      fake,
      table.concat({
        ("local marks = %q"):format(marks),
        "if vim.tbl_contains(arg, 'fetch') then",
        "  local f = assert(io.open(marks .. '/env', 'w'))",
        "  f:write((os.getenv('GCM_INTERACTIVE') or '') .. ' ' .. (os.getenv('GIT_TERMINAL_PROMPT') or ''))",
        "  f:close()",
        ("  local last = vim.uv.now() + %d"):format(2 * PATIENT_MS),
        "  while not vim.uv.fs_stat(marks .. '/go') and vim.uv.now() < last do",
        "    vim.uv.sleep(20)",
        "    vim.uv.update_time()",
        "  end",
        "  assert(io.open(marks .. '/done', 'w')):close()",
        "  os.exit(0)",
        "end",
        "local r = vim.system(vim.list_extend({ 'git' }, arg)):wait()",
        -- raw writes: io.stdout would turn the NUL-separated ls-tree output into text on Windows
        "vim.uv.fs_write(1, r.stdout or '')",
        "vim.uv.fs_write(2, r.stderr or '')",
        "os.exit(r.code)",
      }, "\n")
    )
    local git_was = rules.git
    -- start a fetch that lasts until `release`; the one before has left its mark, but its process may still be ending
    local function slow_fetch(timeout)
      vim.uv.fs_unlink(marks .. "/go")
      vim.uv.fs_unlink(marks .. "/done")
      local v, err
      vim.wait(PATIENT_MS, function()
        v, err = rules.open_vault({ root = clone, fetch_timeout = timeout })
        return not (v and v.warnings[1] or ""):find("still running", 1, true)
      end, 50)
      return v, err
    end
    rules.git = { vim.v.progpath, "-u", "NONE", "-i", "NONE", "-n", "--headless", "-l", fake }
    local slow, slow_err = slow_fetch(300)
    ok(slow ~= nil, "a slow fetch does not stop the read: " .. tostring(slow_err))
    slow = slow or { warnings = {}, family_rules = {} }
    has(slow.warnings[1] or "", "did not finish within", "the wait ends with a warning")
    has(slow.warnings[1] or "", "last commit", "which says how old the ref is")
    ok(slow.family_rules.GIT ~= nil, "and the ref is read as it is")
    local again = rules.open_vault({ root = clone, fetch_timeout = 300 })
    has(
      again and again.warnings[1] or "",
      "still running",
      "no second fetch starts while the first one runs"
    )
    ok(vim.uv.fs_stat(marks .. "/done") == nil, "the fetch outlasts both waits")
    release()
    ok(
      vim.wait(PATIENT_MS, function()
        return vim.uv.fs_stat(marks .. "/done") ~= nil
      end, 50),
      "the fetch that outlasted the wait ran to its end, it was not killed"
    )
    eq(H.read(marks .. "/env"), "never 0", "GCM_INTERACTIVE=never and GIT_TERMINAL_PROMPT=0")

    -- leaving Neovim waits for a fetch that still runs: Neovim takes its child processes down with it when it ends,
    -- which would kill the fetch in the middle of a ref update (the lock the wait above exists to avoid)
    local wait_was = rules.exit_wait_ms
    slow_fetch(100)
    ok(vim.uv.fs_stat(marks .. "/done") == nil, "a second slow fetch is running")
    rules.exit_wait_ms = PATIENT_MS
    vim.defer_fn(release, 200)
    vim.api.nvim_exec_autocmds("VimLeavePre", { group = "CdxRulesFetch" })
    ok(
      vim.uv.fs_stat(marks .. "/done") ~= nil,
      "VimLeavePre waited for the running fetch until it was done"
    )
    -- a fetch that does not come back does not hold the editor longer than the wait
    -- (a bound in ms would measure the machine: that the fetch, which only `release` ends, still runs says it)
    slow_fetch(100)
    rules.exit_wait_ms = 300
    vim.api.nvim_exec_autocmds("VimLeavePre", { group = "CdxRulesFetch" })
    ok(vim.uv.fs_stat(marks .. "/done") == nil, "a stuck fetch holds the exit only for the wait")
    release()
    ok(
      vim.wait(PATIENT_MS, function()
        return vim.uv.fs_stat(marks .. "/done") ~= nil
      end, 50),
      "the stuck fetch is let to its end here, nothing is left running"
    )
    rules.exit_wait_ms = wait_was
    rules.git = git_was
    -- the finished fetch frees the root: the next one runs (and fails, origin is gone)
    local next_warning = ""
    vim.wait(PATIENT_MS, function()
      local v = rules.open_vault({ root = clone, fetch_timeout = PATIENT_MS })
      next_warning = v and v.warnings[1] or ""
      return not next_warning:find("still running", 1, true)
    end, 50)
    has(next_warning, "git fetch failed", "a finished fetch lets the next one start")
  else
    print("n/a  git missing: the git source of the vault is not covered")
  end
end

---Run the checks and put back what it replaced, also when it stops half-way: the specs after this one run in the same
---editor, and with `$RULES_VAULT` left on the fake vault they fail too.
---@param H table
local function spec(H)
  local undos = {}
  local passed, err = pcall(checks, H, function(fn)
    undos[#undos + 1] = fn
  end)
  for i = #undos, 1, -1 do
    undos[i]()
  end
  if not passed then
    error(err, 0)
  end
end

return function(H)
  spec(H)

  -- a run that stops half-way (at its first git call, everything is replaced by then) leaves nothing behind
  if vim.fn.executable("git") == 1 then
    local function state()
      return {
        vault = vim.env.RULES_VAULT or false,
        gitcfg = vim.env.GIT_CONFIG_GLOBAL or false,
        author = vim.env.GIT_AUTHOR_NAME or false,
        notify = vim.notify,
        stdpath = vim.fn.stdpath,
        copy = package.loaded["lib.nvim.cross.copy_to_clipboard"] or false,
      }
    end
    local before = state()
    local stopping = setmetatable({
      eq = function(actual, expected, msg)
        if msg and msg:find("^git init") then
          error("stopped here on purpose", 0)
        end
        H.eq(actual, expected, msg)
      end,
    }, { __index = H })
    local passed, err = pcall(spec, stopping)
    H.eq(passed, false, "the stopped run fails")
    H.eq(err, "stopped here on purpose", "with its own error")
    for what, value in pairs(state()) do
      H.ok(value == before[what], "a stopped run puts back: " .. what)
    end
  end
end
