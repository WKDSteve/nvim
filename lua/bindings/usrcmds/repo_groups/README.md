# `:MyVaults` and `:MyWeb`

Sisters of [`:MyPlugins`](../plugin_repos/README.md) and [`:MyNative`](../native_repos/README.md) for the repos neither
of them lists. The lists are [`plugins.personal.core.repo_groups`](../../../plugins/personal/core/repo_groups.lua).

```vim
:MyVaults list              " per vault: git state and folder, or "not cloned"
:MyVaults clone [name]      " clone what is missing (never overwrites)
:MyVaults fetch [name]      " git fetch, then `list` shows how far a vault is behind
:MyVaults jumpTo <name>     " a new tab on its README, with its folder as the tab's working directory

:MyWeb list                 " the same for the web pages of the apps
:MyWeb clone [name]
:MyWeb pull [name]          " git pull --ff-only, only clean repos; dirty or ahead ones are left alone
:MyWeb open <name>          " the page from disk, in the browser
```

- **`:MyVaults` never pulls.** Several sessions share these checkouts and keep uncommitted files in them, and only the
  tasks hub moves the tasks vault forward. `:MyVaults pull` is missing on purpose.
- `rules-vault` and `tasks-vault` are looked for where `$RULES_VAULT` and `$TASKS_VAULT` point when they are set, every
  other repo at `$REPOS_DIR/<name>`. A clone always goes to `$REPOS_DIR/<name>`.
- A vault that is pushed by hand only (`manual_push`) is named after its clone with the command that installs the hook
  (`:MyGit hooks repo <name>`).
- `:MyPlugins clone` still clones the vaults this config reads itself (`with_plugins`), not all of them.
- `:MyWeb open` starts nothing but the browser, so it works where the desktop apps may not run. `telemetry.web` and
  `tasks-mobile` have no single page in their repo and say so.
- There is no `:MyDesktop`: the desktop apps are what `:MyNative` manages.

Code: `init.lua` (routes), `run.lua` (clone, fetch and pull over a list, shared with `:MyNative`); spec:
`TESTS/repo_groups/repo_groups_spec.lua`.
