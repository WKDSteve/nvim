-- TESTS/spec_options_spec.lua -- drift guard for the install specs of the own plugins: every option of a plugin's
-- `config/DEFAULTS.lua` has to be named in its spec in `lua/plugins/personal/specs/<category>.lua` (set, or commented
-- with its default; the convention is tasks-vault TOOLS/spec-full-options.md). The check itself is
-- `scripts/spec-options/audit.py --strict`, run against this checkout and the plugin checkouts below $REPOS_DIR; the
-- daily workflow spec-options.yml runs the same against `main` of the public plugins. The exceptions of the private
-- plugins come from the tasks-vault file private-skips.json, when it is there.
-- --strict also fails on a value, command or keymap of a plugin that its spec does not name (`Werte:`, `Befehle:`,
-- `Keymaps:`), on a key the spec assigns that the plugin no longer has (`Veraltet:`) and on a plugin segment without
-- its COMMANDS AND KEYMAPS block (`Block:`).
--
-- A gap FAILS this spec (decided 2026-11-17): the fix is a comment line in this repository, and the failure names
-- the missing paths. It says n/a and passes where it cannot judge: no $REPOS_DIR or no python
-- (CI), and on the workstation, whose plugins come from lazy and whose $REPOS_DIR checkouts may be old.
--
-- Each missing option carries, as a hint only, the plugin commit that last changed how often its key occurs in
-- `config/DEFAULTS.lua` (`git log -S<key>`): usually the one that brought it. Git runs only when the spec fails, so a
-- green run is not slower, and only for HINT_BUDGET_MS so a long gap list stays within the file limit.

local HINT_BUDGET_MS = 15000
-- No hint starts later than this after the audit began: the audit may take up to 110 s, one git call up to 5 s, and
-- the file limit of .testing.lua is 120 s.
local HINT_END_MS = 108000

---When the hints have to stop (hrtime ns): HINT_BUDGET_MS after `now`, but never past HINT_END_MS after `t0`.
---@param t0 number hrtime when the audit started
---@param now number hrtime when it finished
---@return number
local function hint_stop(t0, now)
  return math.min(now + HINT_BUDGET_MS * 1e6, t0 + HINT_END_MS * 1e6)
end

---The commit that last changed the count of `path`'s last key in the plugin's DEFAULTS.lua, or nil.
---@param repo string plugin checkout
---@param path string option path, e.g. "display.preview_wrap"
---@return string|nil
local function introduced_by(repo, path)
  local key = path:match("([^.]+)$")
  local res = vim
    .system({
      "git",
      "-C",
      repo,
      "log",
      "-S" .. key,
      "--format=%h",
      "-1",
      "--",
      "lua/*/config/DEFAULTS.lua",
    }, { text = true })
    :wait(5000)
  local sha = res.code == 0 and (res.stdout or ""):match("^(%x+)") or nil
  return sha
end

---The gap lines of the audit output ("<plugin>: `a` (sha), `b` (?)"); `hint(name, path)` names the commit, nil
---when git knows none ("?"), false when the time for hints is used up ("no hint"). Without `hint` the paths stay
---bare.
---@param out string audit.py output
---@param hint? fun(name: string, path: string): string|false|nil
---@return string[]
local function gap_lines(out, hint)
  local gaps = {}
  local current
  for line in out:gmatch("[^\r\n]+") do
    current = line:match("^### (.+)$") or current
    local spec = line:match("^Spec: (.+)$")
    local failed = line:match("^Fehler: (.+)$")
    if spec then
      local paths = {}
      for path in spec:gmatch("`([^`]+)`") do
        if hint then
          local sha = hint(current or "?", path)
          local note = sha == false and "no hint" or sha or "?"
          paths[#paths + 1] = ("`%s` (%s)"):format(path, note)
        else
          paths[#paths + 1] = ("`%s`"):format(path)
        end
      end
      gaps[#gaps + 1] = ("%s: %s"):format(current or "?", table.concat(paths, ", "))
    elseif failed then
      gaps[#gaps + 1] = ("%s: DEFAULTS not readable (%s)"):format(current or "?", failed)
    elseif line:match("^Werte: ") or line:match("^Befehle: ") or line:match("^Keymaps: ") then
      -- the strict findings: values, commands and keymaps the spec does not name
      gaps[#gaps + 1] = ("%s: %s"):format(current or "?", line)
    elseif line:match("^Veraltet: ") or line:match("^Block: ") then
      gaps[#gaps + 1] = ("%s: %s"):format(current or "?", line)
    end
  end
  return gaps
end

---@param H table
local function test_hint_format(H)
  local dir = H.tmpdir()
  -- a throwaway fixture repository: no identity or signing key of the machine is needed
  local base =
    { "git", "-C", dir, "-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false" }
  local function git(...)
    local argv = vim.list_extend(vim.deepcopy(base), { ... })
    local r = vim.system(argv, { text = true }):wait(10000)
    H.eq(r.code, 0, table.concat(argv, " ") .. ": " .. (r.stderr or ""))
    return r.stdout or ""
  end
  git("init", "-q")
  local defaults = dir .. "/lua/demo/config/DEFAULTS.lua"
  local function commit(body, msg)
    H.write(defaults, body)
    git("add", "-A")
    git("commit", "-qm", msg)
  end
  commit("return { display = { width = 1 } }\n", "base")
  commit("return { display = { width = 1, preview_wrap = false } }\n", "wrap")
  local sha = vim.trim(git("log", "--format=%h", "-1"))

  local out = "| table |\n\n### demo\n\nSpec: `display.preview_wrap`, `display.missing_key`\n\n### other\n\n"
    .. "Fehler: boom\n"
  local lines = gap_lines(out, function(name, path)
    H.eq(name, "demo", "the hint is asked for the plugin of the section")
    return introduced_by(dir, path)
  end)
  H.eq(lines, {
    ("demo: `display.preview_wrap` (%s), `display.missing_key` (?)"):format(sha),
    "other: DEFAULTS not readable (boom)",
  }, "each missing option names the commit that brought it, ? when git knows none")
  local strict_out = '### demo\n\nWerte: `a` ohne "x"\nBefehle: `:Demo`\nKeymaps: `<leader>d`\nVeraltet: `old`\n'
    .. "Block: die Zeile `COMMANDS AND KEYMAPS` fehlt im Segment\n"
  H.eq(gap_lines(strict_out), {
    'demo: Werte: `a` ohne "x"',
    "demo: Befehle: `:Demo`",
    "demo: Keymaps: `<leader>d`",
    "demo: Veraltet: `old`",
    "demo: Block: die Zeile `COMMANDS AND KEYMAPS` fehlt im Segment",
  }, "the strict findings of a plugin stay in the message with their line kind")
  H.eq(
    gap_lines(out),
    { "demo: `display.preview_wrap`, `display.missing_key`", "other: DEFAULTS not readable (boom)" },
    "without a hint the paths stay bare"
  )
  H.eq(
    gap_lines(out, function()
      return false
    end)[1],
    "demo: `display.preview_wrap` (no hint), `display.missing_key` (no hint)",
    "paths past the time budget say so instead of ?"
  )
end

return function(H)
  test_hint_format(H)
  H.eq(hint_stop(0, 10e9), 25e9, "after a quick audit the hints get their full budget")
  H.eq(hint_stop(0, 100e9), 108e9, "after a slow audit the hints end in time for the file limit")

  local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h"):gsub("\\", "/")
  local repos = vim.env.REPOS_DIR
  -- $SPEC_OPTIONS_AUDIT names another audit.py, e.g. to try a change of the tool in another worktree.
  local script = vim.env.SPEC_OPTIONS_AUDIT ---@type string|nil
  if not script or script == "" then
    script = root .. "/scripts/spec-options/audit.py"
  end
  -- The first interpreter that answers: on Windows `python3` (and `python`) can be the Microsoft Store stub, which
  -- is on PATH but runs nothing.
  local python = ""
  for _, name in ipairs({ "python3", "python" }) do
    local exe = vim.fn.exepath(name)
    if python == "" and exe ~= "" then
      local probe = vim.system({ exe, "--version" }, { text = true }):wait(10000)
      if
        probe.code == 0 and ((probe.stdout or "") .. (probe.stderr or "")):find("Python 3", 1, true)
      then
        python = exe
      end
    end
  end
  local role_ok, machine = pcall(require, "machine")
  if role_ok and machine.is("workstation") then
    print("n/a  workstation: the plugin checkouts below $REPOS_DIR are not what lazy loads")
    return
  end
  if vim.fn.filereadable(script) ~= 1 or python == "" or not repos or repos == "" then
    print("n/a  no $REPOS_DIR or no python: the spec-options audit cannot run")
    return
  end

  local lib = vim.env.LIB_NVIM_DIR or (repos .. "/lib.nvim")
  -- The audit stops its own children (30 s each, process tree included) and starts none after its
  -- --deadline; waiting 20 s longer than that never leaves a child behind, and both stay under the
  -- 120 s file limit of .testing.lua.
  local argv = {
    python,
    script,
    root,
    repos,
    "--lib",
    lib,
    "--strict",
    "--deadline",
    "90",
    "--hint-budget",
    "0",
  }
  local skips = repos .. "/tasks-vault/TOOLS/scripts/spec-options/private-skips.json"
  if vim.fn.filereadable(skips) == 1 then
    vim.list_extend(argv, { "--private-skips", skips })
  end
  local t0 = vim.uv.hrtime()
  local res = vim.system(argv, { text = true }):wait(110000)
  local out = (res.stdout or "") .. (res.stderr or "")
  H.ok(res.code ~= 124 and res.signal == 0, "audit.py finished within 110 s\n" .. out)
  -- Only the per-plugin sections ("### <name>" then "Spec: ...", "Werte: ...", "Veraltet: ..." or "Fehler: ..."), the
  -- table is noise. The commit
  -- hints only on failure (a green run stays as fast as before) and until hint_stop; later paths say "no hint".
  local gaps = {}
  if res.code ~= 0 then
    local stop = hint_stop(t0, vim.uv.hrtime())
    gaps = gap_lines(out, function(name, path)
      if vim.uv.hrtime() > stop then
        return false
      end
      return introduced_by(repos .. "/" .. name .. ".nvim", path)
    end)
  end
  H.eq(
    res.code,
    0,
    "every DEFAULTS option is named in its install spec and every DEFAULTS loads"
      .. " (add missing ones per TOOLS/spec-full-options.md):\n  "
      .. (#gaps > 0 and table.concat(gaps, "\n  ") or out)
  )
end
