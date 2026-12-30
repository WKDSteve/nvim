-- TESTS/run.lua -- headless spec runner for the pieces of this config that are plain Lua.
--
-- Run from anywhere:
--   nvim -n -i NONE --headless -u NONE -l TESTS/run.lua
-- One spec only:
--   nvim -n -i NONE --headless -u NONE -l TESTS/run.lua help_float
--
-- The specs need lib.nvim; it is looked up like scripts/tasks.lua does
-- ($LIB_NVIM_DIR, $LIB_NVIM_PATH, $REPOS_DIR/lib.nvim, lazy's data folder).
-- Exits 1 when a spec fails, 2 when lib.nvim cannot be found.

local script = debug.getinfo(1, "S").source:sub(2)
local tests_dir = vim.fs.normalize(vim.fs.dirname(script))
local config_root = vim.fs.dirname(tests_dir)

---@param dir string|nil
---@return boolean
local function has_lib(dir)
  return dir ~= nil and dir ~= "" and vim.fn.isdirectory(dir .. "/lua/lib/nvim") == 1
end

---@return string|nil
local function find_lib()
  local repos = vim.env.REPOS_DIR
  local candidates = {
    vim.env.LIB_NVIM_DIR,
    vim.env.LIB_NVIM_PATH,
    (repos and repos ~= "") and (repos .. "/lib.nvim") or "",
    vim.fn.stdpath("data") .. "/lazy/lib.nvim",
  }
  for i = 1, 4 do
    if has_lib(candidates[i]) then
      return candidates[i]
    end
  end
  return nil
end

local lib = find_lib()
if not lib then
  io.stderr:write("error: lib.nvim not found (set LIB_NVIM_DIR or REPOS_DIR)\n")
  os.exit(2)
end

vim.opt.rtp:prepend(config_root)
vim.opt.rtp:append(lib)
-- Specs that start a child Neovim (the CLI end-to-end spec) find lib.nvim the same way.
vim.env.LIB_NVIM_DIR = lib
-- The dashboard remembers its filter through lib.nvim.store.project, which writes below
-- stdpath("cache"): without this every run left one folder per temp vault in the real cache.
local cache_home = vim.fn.tempname() .. "-cache"
vim.env.XDG_CACHE_HOME = cache_home

local H = dofile(tests_dir .. "/harness.lua")

local specs = {
  "plugin_repos/help_float_spec.lua",
  "plugin_repos/jump_spec.lua",
  "plugin_repos/machine_spec.lua",
  "plugin_repos/runner_spec.lua",
  "plugin_repos/binaries_spec.lua",
  "plugin_repos/runner_env_spec.lua",
  "plugin_repos/runner_names_spec.lua",
  "plugin_repos/runner_space_spec.lua",
  "plugin_repos/runner_window_guard_spec.lua",
  "plugin_repos/runner_detached_spec.lua",
  "plugin_repos/runner_service_spec.lua",
  "plugin_repos/orphans_spec.lua",
  "plugin_repos/slim_spec.lua",
  "plugin_repos/list_vaults_spec.lua",
  "plugin_repos/sync_status_reuse_spec.lua",
  "learn_plan_viewer/statusline_spec.lua",
  "learn_plan_viewer/autocmds_spec.lua",
  "learn_plan_viewer/args_spec.lua",
  "autocmd_docs/all_args_spec.lua",
  "wkdbook_picker/wkdbook_picker_spec.lua",
  "native_repos/native_repos_spec.lua",
  "repo_groups/repo_groups_spec.lua",
  "native_repos/workstation_spec.lua",
  "native_repos/async_spec.lua",
  "native_repos/memo_spec.lua",
  "git_hooks/git_hooks_spec.lua",
  "lazydev_root/lazydev_root_spec.lua",
  "dialogs_spec.lua",
  "netrw_off/netrw_off_spec.lua",
  "prefix_collisions_spec.lua",
  "noice/routes_spec.lua",
  "plugins_nui_spec.lua",
  "plugins_keys_mirror_spec.lua",
  "plugins_cmd_mirror_spec.lua",
  "spec_options_spec.lua",
  "plugin_repos/usrcmds_help_spec.lua",
  "bindings_explorer/usrcmds_help_spec.lua",
  "bindings_explorer/report_dir_spec.lua",
  "bindings_explorer/checklist_drift_spec.lua",
  "bindings/insert_moves_spec.lua",
  "bindings/gitsigns_refresh_spec.lua",
  "bindings/copy_ctrl_c_spec.lua",
  "bindings/save_ctrl_s_spec.lua",
  "bindings/undo_select_spec.lua",
  "bindings/quit_all_spec.lua",
  "profile/profile_spec.lua",
  "profile/source_workstation_spec.lua",
  "startup/heartbeat_spec.lua",
  "startup/bootstrap_spec.lua",
  "scripts/role_guard_spec.lua",
  "scripts/luals_scan_compare_spec.lua",
  "repo_backup/repo_backup_spec.lua",
  "machine_once/machine_once_spec.lua",
  "casedesk_gate/casedesk_gate_spec.lua",
  "powershell_profile/powershell_profile_spec.lua",
  "cdx/usrcmds_help_spec.lua",
  "cdx/prompt_templates_spec.lua",
  "cdx/prompt_claim_wording_spec.lua",
  "cdx/rule_bundles_spec.lua",
  "cdx/rule_bundles_vault_spec.lua",
  "cdx/luarc_repos_root_spec.lua",
  "cdx/rules_vault_spec.lua",
  "cdx/setup_cli_path_check_spec.lua",
  "cdx/setup_merge_driver_spec.lua",
  "cdx/setup_vault_hook_spec.lua",
  "cdx/setup_skills_spec.lua",
  "cdx/setup_snapshot_dir_spec.lua",
  "cdx/setup_godebug_spec.lua",
  "cdx/setup_trust_roots_spec.lua",
  "cdx/rule_refs_spec.lua",
  "cdx/standalone_spec.lua",
  "cdx/rule_drift_spec.lua",
  "cdx/new_project_claude_spec.lua",
  "cdx/cloud_push_guard_spec.lua",
  "execute/execute_spec.lua",
  "strip_coauthor/git_spec.lua",
  "strip_coauthor/repin_spec.lua",
  "clipboard/snippets_spec.lua",
  "clipboard/usrcmds_help_spec.lua",
  "neotree/event_handlers_spec.lua",
  "neotree/job_handle_close_spec.lua",
  "blink/path_guard_spec.lua",
  "context_open/providers_spec.lua",
  "ui_open/debug_export_spec.lua",
  "exe_from_cwd/setup_spec.lua",
  "ui_open/paths_spec.lua",
  "sync/sync_classify_spec.lua",
  "sync/sync_state_scope_spec.lua",
  "sync/sync_integration_spec.lua",
  "sync/sync_routes_spec.lua",
  "sync/sync_dash_spec.lua",
  "sync/sync_dash_picker_spec.lua",
  "sync/sync_status_spec.lua",
  "sync/sync_assist_spec.lua",
  "sync/sync_busy_spec.lua",
  "sync/sync_picker_action_spec.lua",
  "ui_statusline_acronyms_slot_spec.lua",
  "ui_statusline_skills_slot_spec.lua",
  "ui_statusline_testing_ci_spec.lua",
  "multicursor/multicursor_spec.lua",
  "config_telemetry/export_dir_spec.lua",
  "ascii_look/ascii_look_spec.lua",
  "scripts/run_all_tests_spec.lua",
  "scripts/machine_guards_spec.lua",
  "scripts/ci_status_spec.lua",
}

-- Optional filter: only the specs whose path contains one of the arguments.
-- `--skip=<part>` leaves out the specs whose path contains <part> (CI skips `sync/`, which works on
-- real git repositories and kills real process trees).
local wanted, skipped = {}, {}
for i = 1, #(arg or {}) do
  local skip = arg[i]:match("^%-%-skip=(.+)$")
  if skip then
    skipped[#skipped + 1] = skip
  else
    wanted[#wanted + 1] = arg[i]
  end
end

---Straight to stdout: `print` in a headless Neovim goes through the message area
---and can run two results together on one line.
---@param s string
local function say(s)
  io.stdout:write(s, "\n")
end

local ran, failed = 0, 0
for _, name in ipairs(specs) do
  local selected = #wanted == 0
  for _, w in ipairs(wanted) do
    if name:find(w, 1, true) then
      selected = true
    end
  end
  for _, s in ipairs(skipped) do
    if name:find(s, 1, true) then
      selected = false
    end
  end
  if selected then
    ran = ran + 1
    local run = dofile(tests_dir .. "/" .. name)
    local ok, err = pcall(run, H)
    H.cleanup()
    vim.fn.delete(cache_home, "rf")
    if ok then
      say(("ok    %s"):format(name))
    else
      failed = failed + 1
      say(("FAIL  %s\n      %s"):format(name, tostring(err)))
    end
  end
end

if ran == 0 then
  say("no spec matched the given name(s)")
  os.exit(2)
end
if failed > 0 then
  say(("\n%d of %d spec(s) failed"):format(failed, ran))
  os.exit(1)
end
say(("\nCONFIG_TESTS_OK (%d spec(s))"):format(ran))
