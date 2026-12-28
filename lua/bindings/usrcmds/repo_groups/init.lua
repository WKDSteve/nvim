---@module 'bindings.usrcmds.repo_groups'
---@brief `:MyVaults {list|clone|fetch|jumpTo}` and `:MyWeb {list|clone|pull|open}` - the repos beside plugins and apps.
---@description
--- Sisters of `:MyPlugins` and `:MyNative` for what neither of them lists (`plugins.personal.core.repo_groups`).
---
---  - `:MyVaults` never pulls: other sessions keep uncommitted files in the shared vault checkouts, and only the tasks
---    hub moves them forward. `fetch` is enough to see in `list` how far one is behind.
---  - `:MyWeb open <name>` opens the page of an app from disk. That is the variant for a machine where the desktop
---    apps may not run; no program is started but the browser.

local notify = require("lib.nvim.notify").create("[usrcmds.repo_groups]")
local composer = require("lib.nvim.bindings.usercmd.composer")
local groups = require("plugins.personal.core.repo_groups")
local ops = require("bindings.usrcmds.plugin_repos.ops")
local run = require("bindings.usrcmds.repo_groups.run")

local uv = vim.uv or vim.loop

local M = {}

---@param list Plugins.Personal.GroupRepo[]
---@param name? string
---@return Plugins.Personal.GroupRepo[]
local function selected(list, name)
  if not name then
    return list
  end
  return vim.tbl_filter(function(entry)
    return entry.name == name
  end, list)
end

---Folder of a repo: its variable when that is set, else `<base>/<name>`.
---@param entry Plugins.Personal.GroupRepo
---@param base string
---@return string
function M.dir_of(entry, base)
  local named = entry.env and vim.env[entry.env]
  if named and named ~= "" then
    return (vim.fs.normalize(named))
  end
  return base .. "/" .. entry.name
end

---Calls `fn(base, opts)` with the repos folder, or says that there is none.
---@param fn fun(base: string, opts: RepoGroups.RunOpts)
local function with_base(fn)
  local base = ops.resolve_base_dir(nil)
  if not base then
    notify.error("REPOS_DIR is not set")
    return
  end
  base = base:gsub("[/\\]+$", "")
  fn(base, {
    dir_of = function(entry)
      return M.dir_of(entry, base)
    end,
  })
end

---Shows per repo of `list` its git state and its folder, or that it is not cloned.
---@param list Plugins.Personal.GroupRepo[]
function M.list(list)
  with_base(function(_, opts)
    local git_state = require("bindings.usrcmds.native_repos").git_state
    local states = {}
    local open = 1 -- held until every question is asked, so an answer that comes at once cannot finish early
    local function settle()
      open = open - 1
      if open > 0 then
        return
      end
      local out, missing = {}, false
      for _, entry in ipairs(list) do
        local state = states[entry.name]
        missing = missing or state == nil
        out[#out + 1] = ("%-19s %-20s %-16s %s"):format(
          entry.name,
          entry.desc,
          state or "not cloned",
          state and opts.dir_of(entry) or ""
        )
      end
      local text = table.concat(out, "\n"):gsub("%s+\n", "\n")
      if missing then
        notify.warn(text)
      else
        notify.info(text)
      end
    end
    for _, entry in ipairs(list) do
      local dir = opts.dir_of(entry)
      if uv.fs_stat(dir) then
        open = open + 1
        git_state(dir, function(state)
          states[entry.name] = state
          settle()
        end)
      end
    end
    settle()
  end)
end

---The folder of one repo, or nil after saying that it is not cloned.
---@param verb string
---@param entry Plugins.Personal.GroupRepo
---@param opts RepoGroups.RunOpts
---@return string|nil
local function cloned_dir(verb, entry, opts)
  local dir = opts.dir_of(entry)
  if uv.fs_stat(dir) then
    return dir
  end
  notify.warn(("%s is not cloned (:%s clone %s)"):format(entry.name, verb, entry.name))
  return nil
end

---Goes to a vault: a new tab with its folder as the working directory and its README. Not `:edit <folder>`: neo-tree
---takes that window over and puts the file of the tab before it back in, with the tree on that file's folder.
---@param entry Plugins.Personal.GroupRepo
function M.jump(entry)
  with_base(function(_, opts)
    local dir = cloned_dir("MyVaults", entry, opts)
    if not dir then
      return
    end
    vim.cmd.tabnew()
    vim.cmd.tcd({ args = { dir }, magic = { file = false } })
    if uv.fs_stat(dir .. "/README.md") then
      vim.cmd.edit({ args = { dir .. "/README.md" }, magic = { file = false } })
    end
  end)
end

---Opens the page of an app in the browser, from disk.
---@param entry Plugins.Personal.GroupRepo
function M.open_page(entry)
  if not entry.page then
    notify.warn(entry.name .. " has no page in its repo that could be opened from disk")
    return
  end
  with_base(function(_, opts)
    local dir = cloned_dir("MyWeb", entry, opts)
    if not dir then
      return
    end
    local file = dir .. "/" .. entry.page
    if not uv.fs_stat(file) then
      notify.error(("%s is missing (:MyWeb pull %s)"):format(file, entry.name))
      return
    end
    local _, err = vim.ui.open(file)
    if err then
      notify.error(err)
    end
  end)
end

---@param path string
---@param desc string
---@param fn fun(name: string|nil)
---@param arg? table
---@return table
local function route(path, desc, fn, arg)
  return {
    path = { path },
    args = arg and { arg } or nil,
    desc = desc,
    run = function(ctx)
      fn(ctx.args and ctx.args.name)
    end,
  }
end

---@param type_name string
---@param optional boolean
---@return table
local function name_arg(type_name, optional)
  return { name = "name", type = type_name, optional = optional }
end

---@return table[]
function M.vault_routes()
  local list = groups.vaults
  return {
    route("list", "Per vault: git state and folder, or that it is not cloned", function()
      M.list(list)
    end),
    route("clone", "Clone the vaults that are missing (never overwrites)", function(name)
      with_base(function(base, opts)
        run.clone(selected(list, name), base, opts)
      end)
    end, name_arg("MYVAULTS_NAME", true)),
    route(
      "fetch",
      "git fetch in the vaults; no pull, other sessions work in these checkouts",
      function(name)
        with_base(function(_, opts)
          run.fetch(selected(list, name), opts)
        end)
      end,
      name_arg("MYVAULTS_NAME", true)
    ),
    route(
      "jumpTo",
      "Go to a vault: a new tab with its folder as working directory, on its README",
      function(name)
        M.jump(selected(list, name)[1])
      end,
      name_arg("MYVAULTS_NAME", false)
    ),
  }
end

---@return table[]
function M.web_routes()
  local list = groups.web
  return {
    route("list", "Per web page: git state and folder, or that it is not cloned", function()
      M.list(list)
    end),
    route("clone", "Clone the web page repos that are missing (never overwrites)", function(name)
      with_base(function(base, opts)
        run.clone(selected(list, name), base, opts)
      end)
    end, name_arg("MYWEB_NAME", true)),
    route(
      "pull",
      "Fast-forward the clean web page repos (git pull --ff-only); dirty or ahead ones are left alone",
      function(name)
        with_base(function(_, opts)
          run.pull(selected(list, name), opts)
        end)
      end,
      name_arg("MYWEB_NAME", true)
    ),
    route("open", "Open the page of an app from disk in the browser", function(name)
      M.open_page(selected(list, name)[1])
    end, name_arg("MYWEB_NAME", false)),
  }
end

---@param type_name string
---@param desc string
---@param list Plugins.Personal.GroupRepo[]
local function register_name(type_name, desc, list)
  composer.register_type(type_name, {
    desc = desc,
    validate = function(raw)
      if #selected(list, raw) > 0 then
        return true, raw, nil
      end
      return false, nil, ("'%s' is not in plugins.personal.core.repo_groups"):format(raw)
    end,
    complete = function(arg_lead)
      local out = {}
      for _, entry in ipairs(list) do
        if entry.name:sub(1, #arg_lead) == arg_lead then
          out[#out + 1] = entry.name
        end
      end
      return out
    end,
  })
end

---Registers `:MyVaults` and `:MyWeb`.
function M.enable()
  register_name("MYVAULTS_NAME", "Name of a vault (rules-vault, tasks-vault, ...)", groups.vaults)
  register_name("MYWEB_NAME", "Name of a web page repo (tasks-web, rules-web, ...)", groups.web)
  composer.verb("MyVaults", {
    desc = "The vault checkouts: state, clone, fetch, open the folder",
    routes = M.vault_routes(),
  })
  composer.verb("MyWeb", {
    desc = "The web pages of the apps: state, clone, pull, open from disk",
    routes = M.web_routes(),
  })
end

return M
