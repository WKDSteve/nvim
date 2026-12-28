# TESTS

Headless specs for the parts of this config that are plain Lua (no UI, no
plugin needed except lib.nvim). Same shape as lib.nvim's own suite: each
`*_spec.lua` returns `function(H)`, `H` is the shared assertion helper
(`harness.lua`: `eq` with deep compare, `ok`, `has`, `lacks`, `tmpdir`,
`write`, `read`, `crlf`).

## Run

From the config root (any directory works, the runner finds its own place):

```sh
nvim -n -i NONE --headless -u NONE -l TESTS/run.lua                 # everything
nvim -n -i NONE --headless -u NONE -l TESTS/run.lua sync_status     # specs whose path contains the argument
```

One line per spec, `CONFIG_TESTS_OK` and exit code 0 when all pass, exit code 1
when one fails, 2 when lib.nvim cannot be found. lib.nvim is looked up in
`$LIB_NVIM_DIR`, `$LIB_NVIM_PATH`, `$REPOS_DIR/lib.nvim`, then lazy.nvim's data
folder (the same order `scripts/tasks.lua` uses).

Runtime: most of a full run on Windows is the `sync/` specs, which work on real
git repositories and kill real process trees: about 1:45 min for all of `sync/`
on an idle machine (measured 2026-11-17, `sync_assist` ~26 s; it was ~50 s
before `sync/fixture.lua` cloned one template remote instead of building every
repo from scratch, ~21 git processes each). Under load a git process on Windows
gets several times slower, so keep fixture git calls few: put a common base into
the template (`F.make(name, base)`), not into each spec. A spec prints its line only when
it is finished, so a silent minute is not a hang. Give a full run a timeout of
at least 5 minutes (a wrapper with the usual 2-minute limit kills it in the
middle of the sync specs), or filter, e.g. `run.lua sync_status`.

CI lints and format-checks this folder and runs every spec except `sync/` (the
`specs` job checks out lib.nvim at `ci-verified`); `--skip=<part>` leaves out the
specs whose path contains `<part>`, e.g. `run.lua --skip=sync/`. The `sync/`
specs stay local: they work on real git repositories and kill real process trees.

## Test sheets

`sheets/*.sheet.lua` are testing.nvim test sheets: each starts a child editor on
the **installed config** (`config = "user"`) and types what a user would. The
catalog `sheets/features.lua` lists the functionalities of this config that
start a process; a sheet with `feature = "<id>"` checks one of them on fixtures
(temp repos as `$REPOS_DIR`, recording stand-ins for the clipboard tool, `gh`,
`winget`: `sheets/fixtures/`), so no real repo, account or clipboard is touched.
They run locally only, by hand (no spec loads them, so neither `TESTS/run.lua`
nor CI runs them; testing.nvim would make them a skip on CI anyway):

```sh
testing sheets run --all --root .            # every sheet, ~4 min
testing perf .                               # the same, with the processes they start
```

In a worktree of this config set `TESTING_USER_CONFIG` to the worktree (else
the sheets run on `%LOCALAPPDATA%\nvim`) and add the worktree to
`TESTING_TRUST_ROOTS`. What only a person can check is in the vault task
`nvim-config/abnahme-prozess-features-der-config-von-hand-zwischenablage`.

## Specs

The specs of the task system (engine, CLI, editor front ends) moved with it into the `tasks.nvim` repo (`TESTS/` there).

| File | Covers |
|---|---|
| `plugins_keys_mirror_spec.lua` | The `keys` of the lazy specs of dap.nvim and ai.nvim against the keymaps those plugins register (needs both checkouts next to lib.nvim or below `$REPOS_DIR`) |
| `plugins_cmd_mirror_spec.lua` | The `cmd` of a lazy spec that loads its plugin by command (rules.nvim) against the user commands the plugin's sources register (n/a without the checkout) |
| `spec_options_spec.lua` | Drift guard of the install specs: every option of an own plugin's `config/DEFAULTS.lua` is named in its spec in `lua/plugins/personal/specs/` (set or commented, tasks-vault `TOOLS/spec-full-options.md`); runs `scripts/spec-options/audit.py --strict` against the checkouts below `$REPOS_DIR` and fails with the missing paths; the exceptions of private plugins come from the tasks-vault file `private-skips.json`. n/a without `$REPOS_DIR` or python (CI) and on the workstation; `$SPEC_OPTIONS_AUDIT` points it at another `audit.py`. The workflow `spec-options.yml` runs the same audit daily against `main` of the public plugins (casedesk and my are listed as omitted); its unit tests: `python -m unittest discover scripts/spec-options` |
| `bindings_explorer/checklist_drift_spec.lua` | `bindings_audit.drift` (`:BindingsRuntimeChecklistDrift`): entries by section/group/code span, ticks/notes/descriptions are not drift, gone/new with line numbers, the backtick-key and `` `` x `` `` spans, the real checklist parses completely |
| `blink/path_guard_spec.lua` | `config.blink_path_guard`: blink.cmp's cmdline `get_completions` gets PATH back when getcompletion() throws (fake module and, on Windows with blink.cmp installed, the real one), the error and success return values pass through, install is idempotent |
| `bindings_explorer/report_dir_spec.lua` | `config.report_dir()` (target of `:Bindings report` and `:BindingsRuntimeChecklist`) names a folder this checkout has, and `BINDINGS-RUNTIME-CHECKLIST.md` sits in it |
| `bindings/copy_ctrl_c_spec.lua` | `<C-c>`: visual yanks the selection to `+`; normal copies the whole buffer only in a file window and says so, never a nofile, float or terminal buffer (register `a`, never the real `+`) |
| `context_open/providers_spec.lua` | the `media`, `hover` and `mdview` providers of `context_open` (`M-o`) against fake plugin modules: a media file is played (`media.play`) and open.nvim's split/vsplit/tab stay out of it; hover is offered for office/video files, a `.pdf` URL only while hover may fetch, and a git object id, never for Markdown or a plain file; mdview for an existing Markdown file when `:MDView` exists, opening it and running `:MDView start`; `M-O` tags a media link `media` and plays it, a plain file stays a path entry; without the plugins nothing is offered |
| `neotree/event_handlers_spec.lua` | the `neo_tree_window_after_open` handler: the tree window gets `foldmethod=manual` / `foldenable` off window-locally (no leak into buffers shown there later or windows split off the editor), also when the tree window is not the current one; hostile arguments do not throw |
| `neotree/job_handle_close_spec.lua` | `config.neotree.job_handle_close`: neo-tree's `utils.job` leaves one open uv process handle per finished job (shown on a fake with the upstream shape); patched, none stays open (also without callback and, when installed, with the real neo-tree module), callbacks get code and stdout, install is idempotent |
| `native_repos/native_repos_spec.lua` | `:MyNative` (`bindings.usrcmds.native_repos`): staleness rule, the natives registry, toolchain plan/split/ensure, what a build/install/uninstall run covers, the routes; a run that throws or an open uninstall question never leaves the command blocked, and every run the spec starts is driven to its end (a later spec in the same process finds `running` free); replaced functions and env are restored on failure too |
| `repo_groups/repo_groups_spec.lua` | `:MyVaults` and `:MyWeb` (`bindings.usrcmds.repo_groups`): the lists, the folder of a vault with and without its variable, clone names the hook of a hand-pushed vault, fetch moves no file, pull leaves a dirty repo alone, `jumpTo` and `open`; every native app is in `$extra` of `sync-machine.ps1` |
| `native_repos/workstation_spec.lua` | `machine_guard` (`lua/machine_guard.lua`, the workstation block) with a simulated workstation: `:MyNative build`/`install`/`deps`, `B` of `:MyPlugins machine` and `:MyPlugins runner start`/`autostart on` refuse with a message, `uninstall`, `runner stop`/`status` and `autostart off`/`status` go on; `lazy_build()` gives `false` (not nil, which would let lazy run a `build.lua`), so telescope-fzf-native and mdview.nvim get no build at all there, and `config.telescope` skips `fzf`; off the workstation all of it goes on. `machine.lua` reads `NVIM_MACHINE_ROLE` trimmed and case-insensitive (any other value means `workstation` with its locks and one error naming it). Uses the `:MyNative` module as `native_repos_spec` left it (no fresh copy); `native_repos_spec`, `plugin_repos/machine_spec` and `plugin_repos/runner_spec` pin the private role, so the suite also passes with `NVIM_MACHINE_ROLE=workstation` |
| `noice/routes_spec.lua` | the generic notify route sits behind the notify skip rules (first match wins; a route without view counts as skip, like noice's `Router.add`); every route (skip or view) names `filter.event`, and one that includes `cmdline` needs a `cmdline_reason`; with noice installed, the same holds for the routes of every enabled preset |
| `ui_open/debug_export_spec.lua` | `config.ui_open`: after `setup()` (Windows) no `_`-prefixed function field and no field holding core's `vim.ui.open` is exported (runtime-analysis' telemetry wraps every function field); the original sits in `_debug.orig_open`, is the pre-setup `vim.ui.open` and is defined in `vim/ui.lua`; a second `setup()` (config reload) keeps the wrapper and the handle |
| `exe_from_cwd/setup_spec.lua` | `config.exe_from_cwd` on Windows: a program in the current directory does not start by its bare name; init.lua sets this before it starts anything; a value that is there stays |
| `ui_open/paths_spec.lua` | `config.ui_open` on Windows: a file or folder goes as one argument to `rundll32.exe`, on the workstation to `explorer.exe`, never through `cmd.exe`; a missing one starts nothing and is named; an address and a launcher named by the caller (`cmd`) stay as they are |
| `startup/bootstrap_spec.lua` | `init.lua` without network or git on a fresh data folder: one error names what is missing (lazy.nvim, lib.nvim) and how to clone it, nothing more is loaded; with both there the start goes on to lazy's setup. Each case is a child Neovim with empty XDG folders and every way to start a program replaced |
| `startup/heartbeat_spec.lua` | `startup.heartbeat`: stalls (> 60 ms, boundary) and busy time per second from synthetic beat times (jitter boundary, a gap split over two seconds, idle seconds, empty input, busy seconds limited to the window, also via `snapshot()`); `start()` honours `vim.g.startup_heartbeat = false` and `= 0`, is idempotent, stops after its window and closes its timer handle, and drops beats queued before the stop; the `:StartupReport` section (`report.heartbeat_lines`): summary, longest stall first, "… n more", busy seconds, recording state, and `report.lines()` carries it |
| `machine_once/machine_once_spec.lua` | `lua/machine_once.lua` with a fake command: the commit-signing step is for OHANA (host compared without case) and the workstation role and is done when the device registry names the machine (first field, comma-separated principals, without case; comments do not count); another machine, headless nvim and a Claude session run nothing; a failed step says so with its output and runs again, so does one that exits 0 without its result; a step whose result is there does not run again; an unknown `NVIM_MACHINE_ROLE` runs no role step. No marker file |
| `strip_coauthor/git_spec.lua` | `scripts/strip_coauthor/git.lua` on a throwaway repo: a trailer on the root commit, both spellings, no cap on the trailer commits, tree/subjects untouched by the rewrite |

Every spec works on a fresh temp directory (`H.tmpdir()`, removed after the
spec); none touches the real vault.
