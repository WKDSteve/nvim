# nvim — module map

> **Generated** by `docmap`. Do not edit by hand — run `:DocMap`
> (or `nvim --headless -l scripts/gen_map.lua`) to regenerate.

**41 modules** · 155 namespaces · 132 helper files

The [interactive map](index.html) has filtering, full descriptions and
source links; this page is the version the code host renders directly.


## Namespaces

```mermaid
flowchart LR
  nlua["nvim"]
  nlua_bindings["bindings"]
  nlua_bindings_autocmds["autocmdsbr/smallWires up every autocmd submodule./small"]
  nlua_bindings_mappings["mappingsbr/smallEntry point to register all keymaps grouped…/small"]
  nlua_bindings_usrcmds["usrcmds"]
  nlua_config["config"]
  nlua_config_fzf["fzfbr/smallfzf-lua configuration./small"]
  nlua_config_lazy["lazybr/smalllazy.nvim's own bootstrap options --…/small"]
  nlua_config_marks["marks"]
  nlua_config_neotest["neotest"]
  nlua_config_neotree["neotree"]
  nlua_config_noice["noicebr/smallnoice.nvim's own opts table…/small"]
  nlua_config_snacks["snacks"]
  nlua_config_telescope["telescopebr/smallModularized Telescope setup./small"]
  nlua_config_ui_statusline["ui_statuslinebr/smallWires this host's own statusline AND…/small"]
  nlua_multicursor["multicursorbr/smallA narrow replacement for vim-visual-multi:…/small"]
  nlua_plugins["plugins"]
  nlua_plugins_colorscheme["colorscheme"]
  nlua_plugins_control["control"]
  nlua_plugins_github_stats["github-stats"]
  nlua_plugins_personal["personalbr/smallPersonal and local development plugins -…/small"]
  nlua_startup["startupbr/smallStartup phase runner with built-in…/small"]
  nlua --> nlua_bindings
  nlua_bindings --> nlua_bindings_autocmds
  nlua_bindings --> nlua_bindings_mappings
  nlua_bindings --> nlua_bindings_usrcmds
  nlua --> nlua_config
  nlua_config --> nlua_config_fzf
  nlua_config --> nlua_config_lazy
  nlua_config --> nlua_config_marks
  nlua_config --> nlua_config_neotest
  nlua_config --> nlua_config_neotree
  nlua_config --> nlua_config_noice
  nlua_config --> nlua_config_snacks
  nlua_config --> nlua_config_telescope
  nlua_config --> nlua_config_ui_statusline
  nlua --> nlua_multicursor
  nlua --> nlua_plugins
  nlua_plugins --> nlua_plugins_colorscheme
  nlua_plugins --> nlua_plugins_control
  nlua_plugins --> nlua_plugins_github_stats
  nlua_plugins --> nlua_plugins_personal
  nlua --> nlua_startup
```


## Dependencies

Which parts of the tree require which, rolled up to the second level.
The [interactive map](index.html)'s **Deps** view has this per module,
in both directions, with load-time and lazy requires told apart.

```mermaid
flowchart LR
  nlua_bindings_mappings["bindings.mappings"]
  nlua_bindings_usrcmds["bindings.usrcmds"]
  nlua_config_ascii_look_lua["config.ascii_look"]
  nlua_config_blink_path_guard_lua["config.blink_path_guard"]
  nlua_config_fzf["config.fzf"]
  nlua_config_marks["marks"]
  nlua_config_neotest["neotest"]
  nlua_config_neotree["neotree"]
  nlua_config_noice["config.noice"]
  nlua_config_snacks["snacks"]
  nlua_config_telemetry_lua["config.telemetry"]
  nlua_config_telescope["config.telescope"]
  nlua_config_ui_statusline["config.ui_statusline"]
  nlua_plugins_completion_lua["plugins.completion"]
  nlua_plugins_control["control"]
  nlua_plugins_fzf_lua["plugins.fzf"]
  nlua_plugins_neotest_lua["plugins.neotest"]
  nlua_plugins_neotree_lua["plugins.neotree"]
  nlua_plugins_personal["plugins.personal"]
  nlua_plugins_snacks_lua["plugins.snacks"]
  nlua_plugins_telescope_lua["plugins.telescope"]
  nlua_plugins_treesitter_lua["plugins.treesitter"]
  nlua_plugins_ui_lua["plugins.ui"]
  nlua_startup_heartbeat_lua["startup.heartbeat"]
  nlua_startup_report_lua["startup.report"]
  nlua_bindings_mappings --> nlua_bindings_usrcmds
  nlua_bindings_mappings --> nlua_config_neotest
  nlua_bindings_usrcmds --> nlua_config_ascii_look_lua
  nlua_bindings_usrcmds --> nlua_plugins_personal
  nlua_config_telemetry_lua --> nlua_plugins_personal
  nlua_config_ui_statusline --> nlua_bindings_usrcmds
  nlua_plugins_completion_lua --> nlua_config_blink_path_guard_lua
  nlua_plugins_fzf_lua --> nlua_config_fzf
  nlua_plugins_neotest_lua --> nlua_config_neotest
  nlua_plugins_neotree_lua --> nlua_config_neotest
  nlua_plugins_neotree_lua --> nlua_config_neotree
  nlua_plugins_personal --> nlua_config_marks
  nlua_plugins_personal --> nlua_config_telemetry_lua
  nlua_plugins_personal --> nlua_plugins_control
  nlua_plugins_snacks_lua --> nlua_config_snacks
  nlua_plugins_telescope_lua --> nlua_config_telescope
  nlua_plugins_treesitter_lua --> nlua_plugins_control
  nlua_plugins_ui_lua --> nlua_config_noice
  nlua_startup_report_lua --> nlua_startup_heartbeat_lua
```


## Modules

| Module | Description | Fns | Docs |
|---|---|---|---|
| `bindings` |  |  |  |
| &nbsp;&nbsp;`bindings.autocmds` | Wires up every autocmd submodule. |  | [README](../../lua/bindings/autocmds/README.md) · [src](../../lua/bindings/autocmds/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.autocmds.general` | Centralized, toggleable autocmd suite with safe defaults and idempotent setup. | 1 | [README](../../lua/bindings/autocmds/general/README.md) · [src](../../lua/bindings/autocmds/general/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.autocmds.git` | Orchestrates all Git-related autocommands by delegating to submodules. | 1 | [README](../../lua/bindings/autocmds/git/README.md) · [src](../../lua/bindings/autocmds/git/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.autocmds.text` | Text-focused autocommands with feature flags. | 2 | [README](../../lua/bindings/autocmds/text/README.md) · [src](../../lua/bindings/autocmds/text/init.lua) |
| &nbsp;&nbsp;`bindings.mappings` | Entry point to register all keymaps grouped by topic. | 1 | [README](../../lua/bindings/mappings/README.md) · [src](../../lua/bindings/mappings/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`utils` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`bindings.mappings.utils.window_zoom` | Toggle maximize current window and restore previous layout sizes. | 4 | [README](../../lua/bindings/mappings/utils/window_zoom/README.md) · [src](../../lua/bindings/mappings/utils/window_zoom/init.lua) |
| &nbsp;&nbsp;`bindings.usrcmds` |  |  | [README](../../lua/bindings/usrcmds/README.md) · [src](../../lua/bindings/usrcmds/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.autocmd_docs` | `:LibAutocmdDocs[Check\|All]` and `:LibUsercmdDocs[Check]` — generate `bindings/autocmd/` and `bindings/usercmd/` markdown from what… | 2 | [src](../../lua/bindings/usrcmds/autocmd_docs/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.bindings_audit` | `:LibBindingsAudit[Keys\|Gaps\|Prefixes\|Naming\|Checklist]`, `:LibKeymapConflicts` and `:BindingsRuntimeChecklist` — cross-registry checks over whatever this… | 1 | [src](../../lua/bindings/usrcmds/bindings_audit/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.bindings_explorer` | `:Bindings` — the composer verb + route table over the BINDINGS corpus (extern cheatsheets under docs/NOTES/ExternPlugins/Bindings + each personal plugin's… | 19 | [README](../../lua/bindings/usrcmds/bindings_explorer/README.md) · [src](../../lua/bindings/usrcmds/bindings_explorer/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`doc` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`docs` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.cdx` | `:Cdx prompt <name>` / `:Cdx open prompt <name>` -- copy a CDX prompt template to the clipboard or open its file for editing. | 13 | [src](../../lua/bindings/usrcmds/cdx/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.clipboard` | `:Clipboard [path] {target}` / `:Clipboard {snippet}` -- copy a well-known directory path or a ready-made Ex command to the clipboard. | 9 | [src](../../lua/bindings/usrcmds/clipboard/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.context_open` | `M-o` / `M-O` / `:ContextOpen` -- one dispatcher unifying "open the thing under the cursor" across gopath.nvim (gF), markdown.nvim (TableView), images.nvim,… | 5 | [README](../../lua/bindings/usrcmds/context_open/README.md) · [src](../../lua/bindings/usrcmds/context_open/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.execute` | `:Execute` -- run the text you point at (a selection, a `code` span, a fenced block, a line). | 6 | [README](../../lua/bindings/usrcmds/execute/README.md) · [src](../../lua/bindings/usrcmds/execute/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.git_hooks` | `:MyGit hooks` - install the git hooks of `scripts/git-hooks/` into the repos under `$REPOS_DIR`. | 18 | [README](../../lua/bindings/usrcmds/git_hooks/README.md) · [src](../../lua/bindings/usrcmds/git_hooks/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.learn_plan_viewer` | `:LearnPlanViewer [week N]` — standalone viewer for the CLI-Lernplan week pages (`docs/ROADMAP/CLI_Lernplan/week-NN.md`). | 6 | [src](../../lua/bindings/usrcmds/learn_plan_viewer/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.native_repos` | `:MyNative {list\|clone\|pull\|deps\|build\|install\|uninstall} [name]` - the native apps next to the plugin checkouts. | 24 | [README](../../lua/bindings/usrcmds/native_repos/README.md) · [src](../../lua/bindings/usrcmds/native_repos/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.plugin_repos` | Clone, remove, fetch, pull, update, reclone, list or switch the source mode of the personal plugin list — plus an interactive picker, a dashboard and the… | 20 | [README](../../lua/bindings/usrcmds/plugin_repos/README.md) · [src](../../lua/bindings/usrcmds/plugin_repos/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.profile` | `:Profile [full\|enterprise]` -- show or switch the config profile (see lua/profile.lua). | 1 | [src](../../lua/bindings/usrcmds/profile/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.telemetry_nvim_config` | `:RATelemetryNvimConfig` / `:RATelemetryNvimConfigFull` -- flat aliases for `:RATelemetry setup nvim-config` / `:RATelemetry full nvim-config`. | 1 | [README](../../lua/bindings/usrcmds/telemetry_nvim_config/README.md) · [src](../../lua/bindings/usrcmds/telemetry_nvim_config/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`bindings.usrcmds.wkdbook_picker` | `:WKDBook [private\|tricentis]`: pick a note of a WKDBook repository. | 4 | [src](../../lua/bindings/usrcmds/wkdbook_picker/init.lua) |
| `config` |  |  |  |
| &nbsp;&nbsp;`config.fzf` | fzf-lua configuration. | 1 | [README](../../lua/config/fzf/README.md) · [src](../../lua/config/fzf/init.lua) |
| &nbsp;&nbsp;`config.lazy` | lazy.nvim's own bootstrap options -- `defaults.lazy = true`, plus a long comment on why remote-managed personal plugins need special handling (dir-mode… | 1 | [README](../../lua/config/lazy/README.md) · [src](../../lua/config/lazy/init.lua) |
| &nbsp;&nbsp;`marks` |  |  |  |
| &nbsp;&nbsp;`neotest` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotest.actions` | Centralized Neotest actions usable by keymaps, usercommands and menus. | 10 | [README](../../lua/config/neotest/actions/README.md) · [src](../../lua/config/neotest/actions/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`adapters` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`autocmds` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotest.commands` | User commands for Neotest based on shared actions. | 1 | [README](../../lua/config/neotest/commands/README.md) · [src](../../lua/config/neotest/commands/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`consumers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotest.core` | Core configuration and utilities for neotest integration | 5 | [README](../../lua/config/neotest/core/README.md) · [src](../../lua/config/neotest/core/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`docs` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotest.highlights` | Neotest highlight groups setup | 1 | [README](../../lua/config/neotest/highlights/README.md) · [src](../../lua/config/neotest/highlights/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`init` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`checks` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotest.keymaps` | Neotest keymaps using centralized actions. | 1 | [README](../../lua/config/neotest/keymaps/README.md) · [src](../../lua/config/neotest/keymaps/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotest.neotree` | Neo-tree integration for Neotest actions. | 3 | [README](../../lua/config/neotest/neotree/README.md) · [src](../../lua/config/neotest/neotree/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotest.telescope` | Telescope picker for Neotest actions. | 1 | [README](../../lua/config/neotest/telescope/README.md) · [src](../../lua/config/neotest/telescope/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`utils` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotest.whichkey` | which-key group label for the Neotest prefix. | 1 | [README](../../lua/config/neotest/whichkey/README.md) · [src](../../lua/config/neotest/whichkey/init.lua) |
| &nbsp;&nbsp;`neotree` |  |  | [README](../../lua/config/neotree/README.md) |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotree.event_handlers` | Neo-tree unified event handlers configuration |  | [README](../../lua/config/neotree/event_handlers/README.md) · [src](../../lua/config/neotree/event_handlers/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.neotree.keymaps` | Centralized, buffer-local Neo-tree keymaps that override defaults consistently. |  | [README](../../lua/config/neotree/keymaps/README.md) · [src](../../lua/config/neotree/keymaps/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`config.neotree.keymaps.filesystem` | Entry point that merges all filesystem keymap modules into a single mapping table. |  | [README](../../lua/config/neotree/keymaps/filesystem/README.md) · [src](../../lua/config/neotree/keymaps/filesystem/init.lua) |
| &nbsp;&nbsp;`config.noice` | noice.nvim's own opts table (cmdline/lsp/messages/popupmenu/presets/ routes/views/notify), assembled here rather than inline in the plugin spec. |  | [README](../../lua/config/noice/README.md) · [src](../../lua/config/noice/init.lua) |
| &nbsp;&nbsp;`snacks` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`config.snacks.mappings` | Keymap definitions for folke/snacks.nvim. | 1 | [README](../../lua/config/snacks/mappings/README.md) · [src](../../lua/config/snacks/mappings/init.lua) |
| &nbsp;&nbsp;`config.telescope` | Modularized Telescope setup. | 4 | [README](../../lua/config/telescope/README.md) · [src](../../lua/config/telescope/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`file_browser` |  |  |  |
| &nbsp;&nbsp;`config.ui_statusline` | Wires this host's own statusline AND tabline into ui.nvim, at UIReady. | 1 | [src](../../lua/config/ui_statusline/init.lua) |
| `multicursor` | A narrow replacement for vim-visual-multi: only the flow that was actually used. | 23 | [src](../../lua/multicursor/init.lua) |
| `plugins` |  |  |  |
| &nbsp;&nbsp;`colorscheme` |  |  |  |
| &nbsp;&nbsp;`control` |  |  |  |
| &nbsp;&nbsp;`github-stats` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`data` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_buffer-ctx.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_cascade.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_cmdlog.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_color_my_ascii.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_debugging.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_diff.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_docmap.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_emojis.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_fileops.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_filetree.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_github_stats.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_gopath.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_hover.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_insights.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_language.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_lib.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_lsp.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_markdown.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_mdview.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_open.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_pdfport.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_pickers.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_recommender.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_replacer.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_reposcope.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`WKDSteve_sandbox.nvim` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`clones` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`paths` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`referrers` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;`views` |  |  |  |
| &nbsp;&nbsp;`plugins.personal` | Personal and local development plugins - the SPEC ENTRY POINT. |  | [README](../../lua/plugins/personal/README.md) · [src](../../lua/plugins/personal/init.lua) |
| &nbsp;&nbsp;&nbsp;&nbsp;`core` |  |  |  |
| &nbsp;&nbsp;&nbsp;&nbsp;`specs` |  |  |  |
| `startup` | Startup phase runner with built-in measurement. | 9 | [README](../../lua/startup/README.md) · [src](../../lua/startup/init.lua) |

## Drift

1 errors · 6 warnings · 105 info

| Severity | Check | Message |
|---|---|---|
| error | `missing-module-tag` | lua/plugins/personal/health.lua has no ---@module annotation |
| warn | `doc-references-missing` | docs/BINDINGS.md:190 references 'bindings.mappings.terminal', but bindings.mappings has no 'terminal' |
| warn | `doc-references-missing` | docs/NOTES/ExternPlugins/Bindings/Keymaps/NeoTree.md:312 references 'config.neotree.keymaps.tests', but config.neotree.keymaps has no 'tests' |
| warn | `missing-summary` | lua/bindings/autocmds/general/defaults.lua has no description line |
| warn | `missing-summary` | lua/bindings/autocmds/git/defaults.lua has no description line |
| warn | `missing-summary` | lua/bindings/autocmds/text/defaults.lua has no description line |
| warn | `missing-summary` | lua/bindings/usrcmds/init.lua has no description line |

<details>
<summary>105 informational findings</summary>


| Check | Message |
|---|---|
| `missing-readme` | lua/config/ui_statusline has no README.md |
| `missing-readme` | lua/multicursor has no README.md |
| `orphaned-class-alias` | alias Fn2 is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Getter is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias FunMap is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias FnN is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Git.Command is declared in lua/@types/git.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias KeymapOpts is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias HighlightGroup is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Git.ModeChar is declared in lua/@types/git.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Fn1 is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias KeymapCallback is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Fn0 is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias AutocmdOpts is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias EventCallback is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class DebugSetupOpts is declared in lua/@types/archive.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class DebugDumpOpts is declared in lua/@types/archive.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Comparator is declared in lua/@types/functional.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class ExtmarkLeakEntry is declared in lua/@types/archive.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class EnableConfig is declared in lua/@types/types.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias BufOrNil is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class BytePosition is declared in lua/@types/tsnode.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias AnyMap is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias LogLevel is declared in lua/@types/log.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Mapper is declared in lua/@types/functional.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias ModuleConfig is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias ModuleFlag is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias TimerCallback is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class TableSliceOptions is declared in lua/@types/functional.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias StringList is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Setter is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Url is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias VoidCallback is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias UserCmdCallback is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class uv.uv_connect_t is declared in lua/@types/vim_uv.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias WinOrNil is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class SafeCallResult is declared in lua/@types/safe.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias TabOrNil is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Predicate is declared in lua/@types/functional.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class ModuleSizeRow is declared in lua/@types/archive.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias OptionToggle is declared in lua/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias MoveDirectionDbg is declared in lua/@types/archive.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Reducer is declared in lua/@types/functional.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class AutoCmds.General.MD.GotoFile.Opts is declared in lua/bindings/autocmds/general/@types/init.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class NoiceConfig is declared in lua/config/@types/noice.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class Cfg.Neotest.Position is declared in lua/config/neotest/@types/init.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class Cfg.Neotest.AdapterConfig is declared in lua/config/neotest/@types/init.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class Cfg.Neotest.Result is declared in lua/config/neotest/@types/init.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class Cfg.Neotest.RunOpts is declared in lua/config/neotest/@types/init.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias NeoTest.Consumers is declared in lua/config/neotest/@types/neotest.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class NeoTest.StrategyResult is declared in lua/config/neotest/@types/neotest.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class NeoTest.RunArgs is declared in lua/config/neotest/@types/neotest.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.Sources.IconVariantKey is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.Sources.IconLength is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.IconFamily is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.OutputFormat is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.FileOperation is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.DeleteMode is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.Backend is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.Actions.PickerType is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.Sources.IconFamily is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.IconVariant is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | alias Cfg.NeoTree.NameLength is declared in lua/config/neotree/@types/aliases.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class snacks.picker.Item is declared in lua/config/snacks/@types/init.lua and referenced by nothing in the tree |
| `orphaned-class-alias` | class Cfg.Snacks is declared in lua/config/snacks/@types/init.lua and referenced by nothing in the tree |
| `param-name-mismatch` | bmap: @param #2 is documented as 'lhs' but the signature declares 'rhs' at that position |
| `param-name-mismatch` | bmap: @param #1 is documented as 'mode' but the signature declares 'lhs' at that position |
| `undocumented-param` | recheck_when_settled: parameters declared 1, with an @param line 0 |
| `unreferenced-module` | bindings.autocmds is required by no other file in the tree |
| `unreferenced-module` | bindings.autocmds.explorer-singleton.smoke is required by no other file in the tree |
| `unreferenced-module` | bindings.mappings is required by no other file in the tree |
| `unreferenced-module` | bindings.usrcmds is required by no other file in the tree |
| `unreferenced-module` | bindings.usrcmds.git_hooks is required by no other file in the tree |
| `unreferenced-module` | bindings.usrcmds.native_repos is required by no other file in the tree |
| `unreferenced-module` | bindings.usrcmds.plugin_repos is required by no other file in the tree |
| `unreferenced-module` | config.exe_from_cwd is required by no other file in the tree |
| `unreferenced-module` | config.lazy is required by no other file in the tree |
| `unreferenced-module` | config.lazydev_root is required by no other file in the tree |
| `unreferenced-module` | config.neotest.autocmds.auto_discovery is required by no other file in the tree |
| `unreferenced-module` | config.neotest.init.checks.adapter is required by no other file in the tree |
| `unreferenced-module` | config.repo_backup is required by no other file in the tree |
| `unreferenced-module` | config.ui_open is required by no other file in the tree |
| `unreferenced-module` | config.ui_statusline is required by no other file in the tree |
| `unreferenced-module` | machine_once is required by no other file in the tree |
| `unreferenced-module` | plugins.colorscheme.tokyonight is required by no other file in the tree |
| `unreferenced-module` | plugins.completion is required by no other file in the tree |
| `unreferenced-module` | plugins.editing is required by no other file in the tree |
| `unreferenced-module` | plugins.essentials is required by no other file in the tree |
| `unreferenced-module` | plugins.fzf is required by no other file in the tree |
| `unreferenced-module` | plugins.git is required by no other file in the tree |
| `unreferenced-module` | plugins.neotest is required by no other file in the tree |
| `unreferenced-module` | plugins.neotree is required by no other file in the tree |
| `unreferenced-module` | plugins.personal.specs.ai is required by no other file in the tree |
| `unreferenced-module` | plugins.personal.specs.edit is required by no other file in the tree |
| `unreferenced-module` | plugins.personal.specs.foundation is required by no other file in the tree |
| `unreferenced-module` | plugins.personal.specs.inspect is required by no other file in the tree |
| `unreferenced-module` | plugins.personal.specs.navigate is required by no other file in the tree |
| `unreferenced-module` | plugins.personal.specs.project is required by no other file in the tree |
| `unreferenced-module` | plugins.personal.specs.view is required by no other file in the tree |
| `unreferenced-module` | plugins.snacks is required by no other file in the tree |
| `unreferenced-module` | plugins.telescope is required by no other file in the tree |
| `unreferenced-module` | plugins.textobjects is required by no other file in the tree |
| `unreferenced-module` | plugins.treesitter is required by no other file in the tree |
| `unreferenced-module` | plugins.ui is required by no other file in the tree |
| `unreferenced-module` | plugins.ui_icons is required by no other file in the tree |

</details>
