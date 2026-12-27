---@module 'bindings.usrcmds.cdx.rules'
---@brief The rule bundles behind `:Cdx rules <name>`: read a bundle file, resolve its rule IDs in `$RULES_VAULT`, assemble the text.
---@description
--- A bundle is a Markdown file in `docs/NOTES/CDX/templates/RULES/` of this
--- config. It names the rules that apply to one occasion (a new chat, a child
--- chat, an orchestrator, work on the workstation, ...) and holds no rule text:
--- that stays in the rules-vault, the one source. The file reads
---
---   # <name>
---
---   <one paragraph: the occasion>
---
---   ## Regeln
---
---   - `ALLG` -- why this family belongs here (free text after the token)
---   - `MASCHINE-01..08`
---   - `GIT-04`
---   - `ruleset:lua`
---
--- Every list item under `## Regeln` starts with one token in backticks:
---
---   FAMILY        every rule of the family, in the order of the numbers
---   ID            one rule (`GIT-04`)
---   ID..NN        a range of one family (`GIT-01..06`, also `GIT-01..GIT-06`)
---   ruleset:NAME  a pointer to a whole ruleset (its families with their sizes
---                 and its `regeln/` documents), not its rules: `lua` alone has
---                 over 450, too many for one prompt
---
--- The rules are `rulesets/<ruleset>/_rules/<FAMILY>/<ID>.md` of `$RULES_VAULT`,
--- whatever ruleset holds the family. The shared checkout of the vault is never
--- pulled (it is read through `origin/main`), so when `$RULES_VAULT` is a git
--- clone with `origin/main` the rules come from that ref, after a short
--- `git fetch` (a failed fetch only warns and reads the ref as it is; one that
--- takes longer than 15 s goes on in the background, never killed, and the
--- warning says how old the ref is; leaving Neovim waits up to 3 s for it); a
--- plain folder is read as it is on disk.
---
--- A rule named twice is used once, at its first place. Anything that does not
--- resolve -- no `$RULES_VAULT`, an unknown family, a missing rule file, an
--- item without a token -- is an error with a message: the text is never
--- shorter than the bundle says.
---
--- The brief form (the default) is the one rules.nvim writes into
--- `kontext/*.md` (`catalog.brief_lines`): one list item with the ID, the title
--- and the rule text up to `Begründung:`/`Beleg:`. The code below is a port of
--- that function and of the part of rules.nvim's parser it needs;
--- `TESTS/cdx/rule_bundles_spec.lua` compares both on every rule of the real
--- vault when rules.nvim is at hand. A rule that has no brief form (a fenced
--- block in its rule text) comes in full, and the head of the text names it.
--- The full form (`--full`) is the rule file below its frontmatter, as it reads
--- in `regeln/*.md`, with reason and evidence.

local M = {}

--- The heading of the section that lists the rules of a bundle.
local RULES_HEADING = "Regeln"

--- The ref of the vault the rules are read from when it is a git clone.
local VAULT_REF = "origin/main"

--- How long to wait for the `git fetch` before reading, in ms. A fetch that takes
--- longer is not killed: killed in the middle of a ref update, git leaves a
--- `*.lock` behind in the shared clone and every later fetch or pull fails on it.
--- It goes on in the background, and the rules come from the ref as it is (`M.exit_wait_ms`: so does leaving Neovim).
local FETCH_TIMEOUT_MS = 15000

--- How long one other git call may take, in ms. These only read, so a killed
--- one leaves nothing behind. A field, so that a spec about what is read (not
--- how fast) can wait longer on a busy machine.
M.git_timeout_ms = 10000

--- The environment of every git call: a git that would ask for credentials
--- fails instead of waiting on a terminal prompt or opening a window of Git
--- Credential Manager, which would hold the editor until the timeout.
local GIT_ENV = { GIT_TERMINAL_PROMPT = "0", GCM_INTERACTIVE = "never" }

--- The program that stands for `git` in every call, with any arguments before
--- the subcommand; a spec puts a stand-in here.
M.git = { "git" }

--- The vault roots whose fetch is still running in the background.
---@type table<string, true>
local fetching = {}

--- How long leaving Neovim waits for such a fetch, in ms. Neovim takes the processes it started down with it when it
--- ends, so a fetch still running then would be killed in the middle of a ref update, with the same `*.lock` as a kill
--- on a timeout. A fetch that is not done by then is lost (a stuck one must not hold the editor for long).
M.exit_wait_ms = 3000

local exit_hook = false

---Let leaving Neovim wait (up to `M.exit_wait_ms`) for a fetch that still runs; registered with the first fetch.
local function ensure_exit_hook()
  if exit_hook then
    return
  end
  exit_hook = true
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = vim.api.nvim_create_augroup("CdxRulesFetch", { clear = true }),
    desc = "wait for a running git fetch of :Cdx rules so that it is not killed mid-update",
    callback = function()
      if next(fetching) ~= nil then
        vim.wait(M.exit_wait_ms, function()
          return next(fetching) == nil
        end, 20)
      end
    end,
  })
end

---@return string
function M.bundle_dir()
  return vim.fs.joinpath(vim.fn.stdpath("config"), "docs", "NOTES", "CDX", "templates", "RULES")
end

---@param dir string
---@return {name: string, kind: string}[]  sorted by name
local function scandir(dir)
  local out = {}
  local handle = vim.uv.fs_scandir(dir)
  while handle do
    local name, kind = vim.uv.fs_scandir_next(handle)
    if not name then
      break
    end
    out[#out + 1] = { name = name, kind = kind }
  end
  table.sort(out, function(a, b)
    return a.name < b.name
  end)
  return out
end

---Every bundle of the folder: the file stem -> the file name. `README.md` describes the folder and is no bundle.
---@return table<string, string> by_stem
---@return string[] stems  sorted
local function list_bundles()
  local by_stem, stems = {}, {}
  for _, entry in ipairs(scandir(M.bundle_dir())) do
    local stem = entry.name:match("^(.+)%.md$")
    if stem and entry.kind ~= "directory" and stem:lower() ~= "readme" then
      by_stem[stem] = entry.name
      stems[#stems + 1] = stem
    end
  end
  return by_stem, stems
end

---The file a typed bundle name means: the exact stem, else the stem in any case.
---@param typed string
---@return string|nil file
---@return string|nil err
function M.resolve(typed)
  local by_stem, stems = list_bundles()
  if by_stem[typed] then
    return by_stem[typed], nil
  end
  for _, stem in ipairs(stems) do
    if stem:lower() == typed:lower() then
      return by_stem[stem], nil
    end
  end
  return nil,
    ("no rule bundle '%s' in %s (have: %s)"):format(
      typed,
      M.bundle_dir(),
      table.concat(stems, ", ")
    )
end

---The names `<Tab>` offers.
---@return string[]
function M.names()
  local _, stems = list_bundles()
  return stems
end

---@param text string
---@return string[]  LF or CRLF, without a trailing empty line
local function split_lines(text)
  local lines = vim.split((text:gsub("\r\n", "\n")), "\n", { plain = true })
  if lines[#lines] == "" then
    lines[#lines] = nil
  end
  return lines
end

---@param path string
---@return string|nil text
---@return string|nil err
local function read_file(path)
  local fh, open_err = io.open(path, "rb")
  if not fh then
    return nil, ("cannot read %s: %s"):format(path, open_err or "unknown error")
  end
  local text = fh:read("*a")
  fh:close()
  return text, nil
end

-- ── the bundle file ──────────────────────────────────────────────────────────

---@class Cdx.Bundle
---@field name string  the file stem
---@field occasion string  the paragraph under the title, joined to one line
---@field tokens {token: string, line: integer}[]  the tokens of the `## Regeln` list, in their order

---Read a bundle file: its occasion and its tokens.
---@param path string
---@return Cdx.Bundle|nil bundle
---@return string|nil err
function M.parse_bundle(path)
  local text, err = read_file(path)
  if not text then
    return nil, err
  end
  local name = vim.fn.fnamemodify(path, ":t:r")
  local occasion, in_title, in_rules, saw_rules = {}, false, false, false
  local tokens = {}
  local fence = false
  for i, line in ipairs(split_lines(text)) do
    local level, heading = line:match("^(#+)%s+(.-)%s*$")
    local fence_line = line:match("^%s*```") ~= nil
    if fence_line then
      -- an example in a fenced block is text: neither a heading nor a rule item
      fence = not fence
    end
    if fence or fence_line then
      in_title = in_title and #occasion == 0
    elseif level then
      in_title = #level == 1
      in_rules = #level == 2 and heading == RULES_HEADING
      saw_rules = saw_rules or in_rules
    elseif in_title and line:find("%S") then
      occasion[#occasion + 1] = vim.trim(line)
    elseif in_title and #occasion > 0 then
      in_title = false
    elseif in_rules and line:match("^%s*[-*] ") then
      local token = line:match("^%s*[-*]%s+`([^`]+)`")
      if not token then
        return nil,
          ("%s:%d: a list item under `## %s` starts with no `token`"):format(path, i, RULES_HEADING)
      end
      tokens[#tokens + 1] = { token = token, line = i }
    end
  end
  if not saw_rules then
    return nil, ("%s: no `## %s` section"):format(path, RULES_HEADING)
  end
  if #tokens == 0 then
    return nil, ("%s: the `## %s` section lists no rule"):format(path, RULES_HEADING)
  end
  if #occasion == 0 then
    return nil, ("%s: no paragraph under the title that names the occasion"):format(path)
  end
  return { name = name, occasion = table.concat(occasion, " "), tokens = tokens }, nil
end

-- ── the vault ────────────────────────────────────────────────────────────────

---@class Cdx.Vault
---@field root string  `$RULES_VAULT`, normalized
---@field ref string|nil  `origin/main` when read from git, nil for a plain folder
---@field sha string|nil  the commit of `ref`
---@field family_ruleset table<string, string>  family -> the ruleset that holds it
---@field family_rules table<string, {id: string, n: integer}[]>  family -> its rules, by number
---@field family_conflict table<string, string>  family -> the two rulesets that both hold it
---@field ruleset_docs table<string, string[]>  ruleset -> its `regeln/*.md` file names, sorted
---@field rulesets string[]  sorted
---@field warnings string[]  what did not stop the read (a failed fetch)
---@field read fun(rels: string[]): table<string, string>|nil, string|nil  the texts of paths relative to the root

---The command line for `argv`, whose first word is `git`, with `M.git` in its place.
---@param argv string[]
---@return string[]
local function git_argv(argv)
  return vim.list_extend(vim.list_extend({}, M.git), argv, 2)
end

---Run a git command that only reads and wait for it; a git that would ask for credentials fails instead.
---@param argv string[]  starting with `git`
---@param opts {stdin: string|nil, timeout: integer}
---@return integer code  124 on a timeout, -1 when it cannot start
---@return string stdout
---@return string stderr
local function run(argv, opts)
  -- vim.system throws when the program cannot be started (ENOENT)
  local ok, res = pcall(function()
    return vim.system(git_argv(argv), { stdin = opts.stdin, env = GIT_ENV }):wait(opts.timeout)
  end)
  if not ok or not res then
    return -1, "", tostring(res)
  end
  return res.code, res.stdout or "", res.stderr or ""
end

---Fetch `origin` into the clone at `root`, waiting at most `timeout` ms. A fetch
---that takes longer is left to finish in the background (never killed, see
---FETCH_TIMEOUT_MS), and while it runs no second one starts for the same root.
---@param root string
---@param timeout integer
---@return string|nil problem  why the ref may be stale; nil when the fetch went through
local function fetch(root, timeout)
  if fetching[root] then
    return "a git fetch started earlier is still running"
  end
  local res
  fetching[root] = true
  ensure_exit_hook()
  local ok, err = pcall(
    vim.system,
    git_argv({ "git", "-C", root, "fetch", "-q", "origin" }),
    { env = GIT_ENV, text = true },
    function(r)
      res = r
      fetching[root] = nil
    end
  )
  if not ok then
    fetching[root] = nil
    return ("git fetch did not start: %s"):format(tostring(err))
  end
  vim.wait(timeout, function()
    return res ~= nil
  end, 20)
  if not res then
    return ("git fetch did not finish within %g s and goes on in the background"):format(
      timeout / 1000
    )
  end
  if res.code ~= 0 then
    return ("git fetch failed (%d): %s"):format(res.code, vim.trim(res.stderr or ""))
  end
  return nil
end

---Index the paths of the vault (relative to its root, `/`-separated) into rulesets, families, rules and documents.
---@param vault Cdx.Vault
---@param rels string[]
---@return string|nil err
local function index_paths(vault, rels)
  local seen_rs = {}
  for _, rel in ipairs(rels) do
    local rs, fam, id, num = rel:match("^rulesets/([^/]+)/_rules/([^/]+)/(([^/]+)%-%d+)%.md$")
    if rs and num == fam then
      local other = vault.family_ruleset[fam]
      if other and other ~= rs then
        -- only a bundle that names the family fails on it (M.expand), not every bundle
        vault.family_conflict[fam] = ("%s and %s"):format(other, rs)
      end
      vault.family_ruleset[fam] = other or rs
      local list = vault.family_rules[fam] or {}
      vault.family_rules[fam] = list
      list[#list + 1] = {
        id = id,
        n = tonumber(id:match("%-(%d+)$")) --[[@as integer]],
      }
      if not seen_rs[rs] then
        seen_rs[rs] = true
        vault.rulesets[#vault.rulesets + 1] = rs
      end
    end
    local drs, doc = rel:match("^rulesets/([^/]+)/regeln/([^/]+%.md)$")
    if drs then
      local docs = vault.ruleset_docs[drs] or {}
      vault.ruleset_docs[drs] = docs
      docs[#docs + 1] = doc
    end
  end
  for _, list in pairs(vault.family_rules) do
    table.sort(list, function(a, b)
      return a.n < b.n
    end)
  end
  for _, docs in pairs(vault.ruleset_docs) do
    table.sort(docs)
  end
  table.sort(vault.rulesets)
  if #vault.rulesets == 0 then
    return ("no rule files in %s%s (want rulesets/<name>/_rules/<FAMILY>/<ID>.md)"):format(
      vault.root,
      vault.ref and (" at " .. vault.ref) or ""
    )
  end
  return nil
end

---Every file below `rulesets/` of a plain folder, relative to the root.
---@param root string
---@return string[]
local function walk_fs(root)
  local out = {}
  local function walk(rel)
    for _, entry in ipairs(scandir(root .. "/" .. rel)) do
      local child = rel .. "/" .. entry.name
      if entry.kind == "directory" then
        walk(child)
      else
        out[#out + 1] = child
      end
    end
  end
  walk("rulesets")
  return out
end

---Read the blobs of `rels` at `ref` with one `git cat-file --batch`.
---@param root string
---@param ref string
---@param rels string[]
---@return table<string, string>|nil texts
---@return string|nil err
local function git_read(root, ref, rels)
  if #rels == 0 then
    return {}, nil
  end
  local input = {}
  for _, rel in ipairs(rels) do
    input[#input + 1] = ref .. ":" .. rel
  end
  local code, out, err = run(
    { "git", "-C", root, "cat-file", "--batch" },
    { stdin = table.concat(input, "\n") .. "\n", timeout = M.git_timeout_ms }
  )
  if code ~= 0 then
    return nil, ("git cat-file in %s failed (%d): %s"):format(root, code, vim.trim(err))
  end
  local texts, pos = {}, 1
  for _, rel in ipairs(rels) do
    local eol = out:find("\n", pos, true)
    if not eol then
      return nil, ("git cat-file in %s: the answer for %s is cut short"):format(root, rel)
    end
    local header = out:sub(pos, eol - 1)
    local size = header:match("^%x+ blob (%d+)$")
    if not size then
      return nil, ("%s is not in %s at %s (%s)"):format(rel, root, ref, header)
    end
    local from = eol + 1
    texts[rel] = out:sub(from, from + tonumber(size) - 1)
    pos = from + tonumber(size) + 1
  end
  return texts, nil
end

---@class Cdx.OpenOpts
---@field root string|nil  defaults to `$RULES_VAULT`
---@field fetch boolean|nil  `git fetch` before reading a git clone (default true)
---@field fetch_timeout integer|nil  ms to wait for that fetch (default FETCH_TIMEOUT_MS)

---The rules-vault of `$RULES_VAULT`: its rulesets, families and rules, read from `origin/main` or from the folder.
---@param opts Cdx.OpenOpts|nil
---@return Cdx.Vault|nil vault
---@return string|nil err
function M.open_vault(opts)
  opts = opts or {}
  local root = opts.root or vim.env.RULES_VAULT
  if not root or root == "" then
    return nil,
      "$RULES_VAULT is not set (setup-claude-code sets it when $REPOS_DIR/rules-vault exists)"
  end
  root = vim.fs.normalize(root)
  if vim.fn.isdirectory(root) ~= 1 then
    return nil, ("$RULES_VAULT is no folder: %s"):format(root)
  end
  ---@type Cdx.Vault
  local vault = {
    root = root,
    family_ruleset = {},
    family_rules = {},
    family_conflict = {},
    ruleset_docs = {},
    rulesets = {},
    warnings = {},
    read = function()
      return {}, nil
    end,
  }

  local is_git = vim.fn.executable("git") == 1
    and (vim.uv.fs_stat(root .. "/.git") ~= nil)
    and run(
        { "git", "-C", root, "rev-parse", "--verify", "-q", VAULT_REF .. "^{commit}" },
        { timeout = M.git_timeout_ms }
      )
      == 0
  if is_git then
    if opts.fetch ~= false then
      local problem = fetch(root, opts.fetch_timeout or FETCH_TIMEOUT_MS)
      if problem then
        local _, age = run(
          { "git", "-C", root, "log", "-1", "--format=%cr", VAULT_REF },
          { timeout = M.git_timeout_ms }
        )
        age = vim.trim(age)
        vault.warnings[#vault.warnings + 1] = ("%s in %s, reading %s as it is%s"):format(
          problem,
          root,
          VAULT_REF,
          age ~= "" and (" (last commit %s)"):format(age) or ""
        )
      end
    end
    local code, sha, err = run(
      { "git", "-C", root, "rev-parse", "--short", VAULT_REF .. "^{commit}" },
      { timeout = M.git_timeout_ms }
    )
    if code ~= 0 then
      return nil, ("cannot read %s in %s: %s"):format(VAULT_REF, root, vim.trim(err))
    end
    vault.ref, vault.sha = VAULT_REF, vim.trim(sha)
    local lcode, listing, lerr = run(
      { "git", "-C", root, "ls-tree", "-r", "-z", "--name-only", VAULT_REF, "--", "rulesets" },
      { timeout = M.git_timeout_ms }
    )
    if lcode ~= 0 then
      return nil, ("cannot list %s in %s: %s"):format(VAULT_REF, root, vim.trim(lerr))
    end
    local rels = vim.split(listing, "\0", { plain = true, trimempty = true })
    local ierr = index_paths(vault, rels)
    if ierr then
      return nil, ierr
    end
    vault.read = function(wanted)
      return git_read(root, VAULT_REF, wanted)
    end
    return vault, nil
  end

  if vim.fn.isdirectory(root .. "/rulesets") ~= 1 then
    return nil, ("$RULES_VAULT has no rulesets folder: %s/rulesets"):format(root)
  end
  local ierr = index_paths(vault, walk_fs(root))
  if ierr then
    return nil, ierr
  end
  vault.read = function(wanted)
    local texts = {}
    for _, rel in ipairs(wanted) do
      local text, err = read_file(root .. "/" .. rel)
      if not text then
        return nil, err
      end
      texts[rel] = text
    end
    return texts, nil
  end
  return vault, nil
end

---Where a family's rules sit, for messages.
---@param vault Cdx.Vault
---@param family string
---@return string
local function family_where(vault, family)
  return ("rulesets/%s/_rules/%s of %s%s"):format(
    vault.family_ruleset[family],
    family,
    vault.root,
    vault.ref and (" at %s (%s)"):format(vault.ref, vault.sha) or ""
  )
end

---@class Cdx.Item
---@field kind "rule"|"ruleset"
---@field id string|nil  for a rule
---@field ruleset string  the ruleset of the rule, or the one pointed to

---One token of a bundle to its items: rules in their order, or one ruleset pointer.
---@param vault Cdx.Vault
---@param token string
---@return Cdx.Item[]|nil items
---@return string|nil err
function M.expand(vault, token)
  local ruleset = token:match("^ruleset:([%w_%-]+)$")
  if ruleset then
    if not vim.tbl_contains(vault.rulesets, ruleset) then
      return nil,
        ("no ruleset '%s' in %s (have: %s)"):format(
          ruleset,
          vault.root,
          table.concat(vault.rulesets, ", ")
        )
    end
    return { { kind = "ruleset", ruleset = ruleset } }, nil
  end

  local family, from, to = token:match("^(%u[%u%d]*)%-(%d+)%.%.(%d+)$")
  if not family then
    local to_family
    family, from, to_family, to = token:match("^(%u[%u%d]*)%-(%d+)%.%.(%u[%u%d]*)%-(%d+)$")
    if family and to_family ~= family then
      return nil, ("range %s spans two families"):format(token)
    end
  end
  local single
  if not family then
    family, single = token:match("^(%u[%u%d]*)%-(%d+)$")
  end
  if not family then
    family = token:match("^(%u[%u%d]*)$")
  end
  if not family then
    return nil, ("not a rule token: %q (want FAMILY, ID, ID..NN or ruleset:NAME)"):format(token)
  end
  local rs = vault.family_ruleset[family]
  if not rs then
    return nil,
      ("no family %s in any ruleset of %s%s"):format(
        family,
        vault.root,
        vault.ref and (" at " .. vault.ref) or ""
      )
  end

  if vault.family_conflict[family] then
    return nil, ("family %s is in two rulesets: %s"):format(family, vault.family_conflict[family])
  end
  local rules = vault.family_rules[family]
  local items = {}
  if single or from then
    local by_n = {}
    for _, r in ipairs(rules) do
      by_n[r.n] = r.id
    end
    local lo = tonumber(single or from) --[[@as integer]]
    local hi = tonumber(single or to) --[[@as integer]]
    if hi < lo then
      return nil, ("range %s runs backwards"):format(token)
    end
    for n = lo, hi do
      if not by_n[n] then
        return nil,
          ("no rule %s-%02d in %s (token %s)"):format(family, n, family_where(vault, family), token)
      end
      items[#items + 1] = { kind = "rule", id = by_n[n], ruleset = rs }
    end
  else
    for _, r in ipairs(rules) do
      items[#items + 1] = { kind = "rule", id = r.id, ruleset = rs }
    end
  end
  return items, nil
end

---The path of a rule file relative to the vault root.
---@param vault Cdx.Vault
---@param id string
---@return string
local function rule_rel(vault, id)
  local family = id:match("^(.-)%-%d+$")
  return ("rulesets/%s/_rules/%s/%s.md"):format(vault.family_ruleset[family], family, id)
end

-- ── one rule file (a port of rules.nvim's parser and catalog.brief_lines) ────

---@class Cdx.RuleFile
---@field id string
---@field lines string[]  the body below the frontmatter (minus one blank separator line)
---@field heading integer|nil  the heading that names the rule
---@field block {s: integer, e: integer}|nil  the ```rule block

---@param s string
---@return integer
local function last_non_space(s)
  local i = #s
  while i > 0 and s:find("^%s", i) do
    i = i - 1
  end
  return i
end

---Split the text of a rule file into its body, its heading and its ```rule block; the id in its frontmatter must be
---the one its file name promises.
---@param label string  the file, for messages
---@param text string
---@param id string
---@return Cdx.RuleFile|nil rule_file
---@return string|nil err
function M.parse_rule_text(label, text, id)
  local lines = split_lines(text)
  if lines[1] ~= "---" then
    return nil, ("%s: no frontmatter"):format(label)
  end
  local close
  for i = 2, #lines do
    if lines[i] == "---" then
      close = i
      break
    end
  end
  if not close then
    return nil, ("%s: frontmatter is not closed by a second `---` line"):format(label)
  end
  local fm_id
  for i = 2, close - 1 do
    fm_id = fm_id or lines[i]:match("^id:%s*(.-)%s*$")
  end
  if fm_id ~= id then
    return nil, ("%s: frontmatter id %s is not %s"):format(label, tostring(fm_id), id)
  end
  local body_from = close + 1
  if (lines[body_from] or "") == "" and lines[body_from + 1] ~= nil then
    body_from = body_from + 1
  end
  local body = {}
  for i = body_from, #lines do
    body[#body + 1] = lines[i]
  end
  ---@type Cdx.RuleFile
  local rule_file = { id = id, lines = body }

  -- the headings above the rule block (outside a fence) and the (one) rule block, as rules.nvim's parser finds them
  local fence = 0
  local first_heading, last_heading
  for i, line in ipairs(body) do
    if line:match("^```rule%s*$") then
      for j = i + 1, #body do
        if body[j]:match("^```%s*$") then
          rule_file.block = { s = i, e = j }
          break
        end
      end
      if not rule_file.block then
        return nil, ("%s: unterminated ```rule block"):format(label)
      end
      break
    elseif fence > 0 then
      local ticks = line:match("^(`+)%s*$")
      if ticks and #ticks >= fence then
        fence = 0
      end
    elseif line:match("^```") then
      fence = #line:match("^(`+)")
    elseif line:match("^#+%s+%S") then
      first_heading = first_heading or i
      last_heading = i
    end
  end
  rule_file.heading = rule_file.block and last_heading or first_heading
  return rule_file, nil
end

---@param line string
---@return boolean
local function is_reason(line)
  return line:sub(1, #"Begründung:") == "Begründung:" or line:sub(1, #"Beleg:") == "Beleg:"
end

---A paragraph that starts with this holds rule text the brief form leaves out: it ends the brief form like a reason
---does, but the item says that there is more.
---@param line string
---@return boolean
local function is_details(line)
  return line:sub(1, #"Einzelheiten:") == "Einzelheiten:"
end

local MORE = " (→ Einzelheiten)"

---@param para string[]
---@param first boolean
---@return string[]
local function brief_paragraph(para, first)
  if para[1]:match("^%s*[-*] ") or para[1]:match("^%s*%d+%. ") then
    local out = {}
    for _, line in ipairs(para) do
      out[#out + 1] = "  " .. line
    end
    return out
  end
  local words = {}
  for _, line in ipairs(para) do
    words[#words + 1] = vim.trim(line)
  end
  local text = table.concat(words, " ")
  return { first and text or ("  " .. text) }
end

---The brief form of a rule: one list item with its id, its title and its rule paragraphs up to `Einzelheiten:`,
---`Begründung:` or `Beleg:`; with an `Einzelheiten:` paragraph the item ends with `(→ Einzelheiten)`.
---@param rule_file Cdx.RuleFile
---@return string[]|nil lines
---@return string|nil err
function M.brief_lines(rule_file)
  local lines = rule_file.lines
  if not rule_file.heading then
    return nil, "no heading that names the rule"
  end
  local heading_text = lines[rule_file.heading]:match("^#+%s+(.*)$") or ""
  heading_text = heading_text:sub(1, last_non_space(heading_text))
  local tick = "`" .. rule_file.id .. "`"
  local title = heading_text
  if heading_text:sub(1, #tick) == tick then
    title = heading_text:sub(#tick + 1):match("^%s+—%s+(.*)$") or heading_text
  end
  local block = rule_file.block
  local paras, para = {}, {}
  local in_fence, in_reason, fence_in_rule = false, false, false
  for i = rule_file.heading + 1, #lines do
    local line = lines[i]
    local text = true
    if block and i >= block.s and i <= block.e then
      text = false
    elseif line:match("^%s*```") then
      in_fence = not in_fence
      fence_in_rule = fence_in_rule or not in_reason
      text = false
    elseif in_fence then
      text = false
    end
    if text then
      if #para == 0 and (is_reason(line) or is_details(line)) then
        in_reason = true
      end
      if line == "---" or line:match("^#+%s") and #line:match("^(#+)") <= 6 then
        break
      elseif not line:find("%S") then
        if #para > 0 then
          paras[#paras + 1] = para
          para = {}
        end
      else
        para[#para + 1] = line
      end
    end
  end
  if #para > 0 then
    paras[#paras + 1] = para
  end
  local out = {}
  local more = false
  for _, p in ipairs(paras) do
    more = more or is_details(p[1])
  end
  for _, p in ipairs(paras) do
    if is_reason(p[1]) or is_details(p[1]) then
      break
    end
    for _, l in ipairs(brief_paragraph(p, #out == 0)) do
      out[#out + 1] = l
    end
  end
  if #out == 0 then
    return nil, "no rule text before `Begründung:`/`Beleg:`"
  end
  if fence_in_rule then
    return nil, "a fenced block in the rule text has no place in the brief form"
  end
  local item = ("- `%s` **%s**:"):format(rule_file.id, title)
  if out[1]:sub(1, 2) == "  " then
    table.insert(out, 1, item)
  else
    out[1] = item .. " " .. out[1]
  end
  if more then
    out[#out] = out[#out] .. MORE
  end
  return out, nil
end

---The full form of a rule: its body without the closing `---` separator and the blank lines around it.
---@param rule_file Cdx.RuleFile
---@return string[]
function M.full_lines(rule_file)
  local out = vim.list_extend({}, rule_file.lines)
  while #out > 0 and (out[#out] == "---" or not out[#out]:find("%S")) do
    out[#out] = nil
  end
  while #out > 0 and not out[1]:find("%S") do
    table.remove(out, 1)
  end
  return out
end

---The pointer that stands for a whole ruleset: its families with their sizes and its `regeln/` documents.
---@param vault Cdx.Vault
---@param ruleset string
---@return string[]|nil lines
---@return string|nil err
local function ruleset_lines(vault, ruleset)
  local fams, families, total = {}, {}, 0
  for fam, rs in pairs(vault.family_ruleset) do
    if rs == ruleset then
      fams[#fams + 1] = fam
    end
  end
  table.sort(fams)
  for _, fam in ipairs(fams) do
    local n = #vault.family_rules[fam]
    total = total + n
    families[#families + 1] = ("%s %d"):format(fam, n)
  end
  local docs = {}
  for _, doc in ipairs(vault.ruleset_docs[ruleset] or {}) do
    docs[#docs + 1] = ("`$RULES_VAULT/rulesets/%s/regeln/%s`"):format(ruleset, doc)
  end
  if #docs == 0 then
    return nil, ("ruleset %s has no regeln/*.md documents to point to"):format(ruleset)
  end
  return {
    ("- Regelwerk `%s` (%d Regeln; Familien %s): vor der Arbeit lesen, was die Aufgabe berührt: %s."):format(
      ruleset,
      total,
      table.concat(families, ", "),
      table.concat(docs, ", ")
    ),
  },
    nil
end

-- ── the text of a bundle ─────────────────────────────────────────────────────

---@class Cdx.AssembleOpts : Cdx.OpenOpts
---@field full boolean|nil  the full text of each rule instead of its brief form

---@class Cdx.Assembled
---@field text string
---@field count integer  the number of rules in the text
---@field warnings string[]  what did not stop the text (a failed fetch)

---The text of a bundle: a heading with the occasion, then every rule in the order of the bundle (each once).
---@param bundle Cdx.Bundle
---@param opts Cdx.AssembleOpts|nil
---@return Cdx.Assembled|nil result
---@return string|nil err
function M.assemble(bundle, opts)
  opts = opts or {}
  local vault, verr = M.open_vault(opts)
  if not vault then
    return nil, verr
  end
  local seen, items, rels = {}, {}, {}
  for _, t in ipairs(bundle.tokens) do
    local expanded, eerr = M.expand(vault, t.token)
    if not expanded then
      return nil, ("%s.md:%d: %s"):format(bundle.name, t.line, eerr)
    end
    for _, item in ipairs(expanded) do
      local key = item.kind == "rule" and item.id or ("ruleset:" .. item.ruleset)
      if not seen[key] then
        seen[key] = true
        items[#items + 1] = item
        if item.kind == "rule" then
          rels[#rels + 1] = rule_rel(vault, item.id --[[@as string]])
        end
      end
    end
  end
  local texts, rerr = vault.read(rels)
  if not texts then
    return nil, rerr
  end

  local rulesets_used, count, blocks, unbriefed = {}, 0, {}, {}
  for _, item in ipairs(items) do
    if not vim.tbl_contains(rulesets_used, item.ruleset) then
      rulesets_used[#rulesets_used + 1] = item.ruleset
    end
    local lines
    if item.kind == "ruleset" then
      local lerr
      lines, lerr = ruleset_lines(vault, item.ruleset)
      if not lines then
        return nil, lerr
      end
    else
      local id = item.id --[[@as string]]
      local rel = rule_rel(vault, id)
      local rule_file, perr = M.parse_rule_text(rel, texts[rel] or "", id)
      if not rule_file then
        return nil, perr
      end
      if not opts.full then
        lines = M.brief_lines(rule_file)
        if not lines then
          -- no brief form: the rule in full, named in the head, never left out
          unbriefed[#unbriefed + 1] = ("`%s`"):format(id)
        end
      end
      lines = lines or M.full_lines(rule_file)
      count = count + 1
    end
    blocks[#blocks + 1] = table.concat(lines, "\n")
  end

  local sources = {}
  for _, rs in ipairs(rulesets_used) do
    sources[#sources + 1] = ("`rulesets/%s`"):format(rs)
  end
  local at = vault.ref and (", Stand `%s` %s"):format(vault.ref, vault.sha) or ""
  local form = opts.full and "Wortlaut mit Begründung und Beleg"
    or ("Kurzform; Wortlaut mit Begründung und Beleg: `:Cdx rules %s --full` oder `$RULES_VAULT/rulesets/<regelwerk>/regeln/`"):format(
      bundle.name
    )
  local head = {
    ("# Regeln: %s"):format(bundle.name),
    "",
    bundle.occasion,
    "",
    ("Aus dem rules-vault (%s%s), %s. Verweise per Regel-ID."):format(
      table.concat(sources, ", "),
      at,
      form
    ),
  }
  if #unbriefed > 0 then
    head[#head + 1] = ""
    head[#head + 1] = ("Im Wortlaut, weil ohne Kurzform: %s."):format(table.concat(unbriefed, ", "))
  end
  local sep = (opts.full or #unbriefed > 0) and "\n\n" or "\n"
  return {
    text = table.concat(head, "\n") .. "\n\n" .. table.concat(blocks, sep),
    count = count,
    warnings = vault.warnings,
  },
    nil
end

return M
