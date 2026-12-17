-- .testing.lua -- what testing.nvim needs to know about this config. Read as DATA (no calls, no `vim`): the config's
-- own specs run through TESTS/run.lua; testing.nvim runs them too for `testing ci commit` and the sheets.
return {
  sheets = {
    -- The config lives in a folder `nvim`; its tasks and its checkout are `nvim-config`. The test sheets name it so
    -- in a task's block (`nvim-config/TESTS/sheets/...`), where tasks-desktop looks for their snapshots.
    project = "nvim-config",
    -- This project IS a Neovim config: its `config = "user"` sheets run on the root of the run (this checkout, a
    -- worktree, the commit `testing ci commit` checks), not on the installed config in %LOCALAPPDATA%\nvim
    -- (testing.nvim docs/SHEETS.md). The smoke sheet checks that the config it starts is that root.
    user_config = "root",
  },
  -- TESTS/sheets_spec.lua runs every sheet as a busted case (`sheet:<id>`, the name `testing sheets report` reads);
  -- every other spec is sniffed as before. Its time limits are in its own header (`@timeout`), not here.
  dialect = { ["TESTS/sheets_spec.lua"] = "busted", ["*"] = "auto" },
  -- What a sheet's child editor reads through the spec's child (a `config = "user"` child inherits only the spec
  -- child's environment): the config's paths (`REPOS_DIR`, `TASKS_VAULT`: gopath-task-ids and the :MyPlugins sheets)
  -- and where the user's config and data are when they are set. `RULES_VAULT` is the rules vault that
  -- TESTS/cdx/rule_drift_spec.lua and the cdx-rules sheet read; without it both end as n/a or red.
  env_allow = {
    "REPOS_DIR",
    "TASKS_VAULT",
    "RULES_VAULT",
    "TESTING_USER_CONFIG",
    "TESTING_USER_DATA",
  },
  -- The `sync/` specs build real git repositories and run real git on them (TESTS/README.md): `sync_assist` takes
  -- ~26 s on an idle machine, and a git process on Windows gets several times slower while other sessions run their
  -- suites. The default 60 s per file turned a slow machine into a REGRESSION (2026-11-16, 131 s under load, before
  -- the fixture was cut from ~21 to 3 git processes per repo); 120 s keeps a hang a timeout and load a pass.
  timeouts = { file_ms = 120000 },
  -- TESTS/cdx/rule_drift_spec.lua checks these markdown files for copied rule text. A commit that changes only them
  -- would be DOCS-ONLY and not run, so a copied rule (the typical change there) would go out unchecked; listed here
  -- they count as code. Exactly the files the spec reads; the glob cannot leave out the `*_standalone.md` templates
  -- the spec skips, so a commit of one of those runs too.
  -- `testing ci land` (CI-05): this config is public, so a push goes to a check branch `ci/nvim-<sha>` first, the hosted
  -- legs of .github/workflows/ci.yml (stylua, luacheck, specs) run there, and `main` moves only once they are green.
  -- The workflow runs on `ci/**` for that (`on: push: branches`). The hosted run does not replace the local suite
  -- (the `sync/` specs, the sheets and everything that needs the plugin checkouts); `ci commit` still runs it per commit.
  ci = { workflow = { name = "nvim", land = true } },
  ci_commit = {
    docs_as_code = {
      "docs/NOTES/CDX/CLAUDE.global.md",
      "docs/NOTES/CDX/templates/PROMPT/*.md",
      "docs/NOTES/CDX/templates/*/CLAUDE.md",
      "docs/NOTES/CDX/skills/*/SKILL.md",
    },
  },
}
