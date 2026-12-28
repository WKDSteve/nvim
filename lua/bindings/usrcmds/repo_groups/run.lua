---@module 'bindings.usrcmds.repo_groups.run'
---@brief Clone, fetch and pull over a list of repos with one message at the end, for `:MyNative`, `:MyVaults`, `:MyWeb`.

local notify = require("lib.nvim.notify").create("[usrcmds.repo_groups]")
local ops = require("bindings.usrcmds.plugin_repos.ops")

local uv = vim.uv or vim.loop

local M = {}

---@class RepoGroups.RunOpts
---@field dir_of fun(entry: Plugins.Personal.Entry): string  Folder of a repo
---@field changed? fun(dir: string)  Called for every repo a clone or pull may have changed

---@param lines string[]
---@param failed { item: Plugins.Personal.Entry, err: string }[]
---@param what string
local function report(lines, failed, what)
  for _, f in ipairs(failed) do
    lines[#lines + 1] = ("%s: %s failed: %s"):format(f.item.name, what, vim.trim(f.err))
  end
  local text = table.concat(lines, "\n")
  if #failed > 0 then
    notify.warn(text)
  else
    notify.info(text)
  end
end

---@param entry Plugins.Personal.Entry
---@return string
local function name_of(entry)
  return entry.name
end

---Clones the repos of `list` that are missing into `base`; what is there is left alone.
---@param list Plugins.Personal.GroupRepo[]
---@param base string
---@param opts RepoGroups.RunOpts
function M.clone(list, base, opts)
  local notes, present = {}, 0
  ops.run_sequential(
    list,
    function(entry, on_done)
      if uv.fs_stat(opts.dir_of(entry)) then
        present = present + 1
        on_done(true)
        return
      end
      ops.clone_one({ repo = entry.repo, name = entry.name }, base, function(status, err)
        if status == "cloned" then
          notes[#notes + 1] = entry.name .. ": cloned"
          if entry.manual_push then
            notes[#notes + 1] = ("  pushed by hand only: run :MyGit hooks repo %s"):format(
              entry.name
            )
          end
        elseif status == "exists" then
          present = present + 1
        end
        if opts.changed then
          opts.changed(base .. "/" .. entry.name)
        end
        on_done(status ~= "failed", err)
      end)
    end,
    name_of,
    function(_, failed)
      notes[#notes + 1] = ("%d already there"):format(present)
      report(notes, failed, "clone")
    end
  )
end

---Runs `git fetch` in the repos of `list` that are there. Moves no branch and touches no file.
---@param list Plugins.Personal.GroupRepo[]
---@param opts RepoGroups.RunOpts
function M.fetch(list, opts)
  local notes = {}
  ops.run_sequential(
    list,
    function(entry, on_done)
      local dir = opts.dir_of(entry)
      if not uv.fs_stat(dir) then
        notes[#notes + 1] = entry.name .. ": not cloned"
        on_done(true)
        return
      end
      ops.fetch_one(dir, function(ok, err, changed)
        if ok then
          notes[#notes + 1] = entry.name .. (changed and ": new commits fetched" or ": nothing new")
        end
        on_done(ok, err)
      end)
    end,
    name_of,
    function(_, failed)
      report(notes, failed, "fetch")
    end
  )
end

---Fast-forwards the clean repos of `list` (`git pull --ff-only`); a dirty or ahead one is left alone and named.
---@param list Plugins.Personal.Entry[]
---@param opts RepoGroups.RunOpts
function M.pull(list, opts)
  local notes = {}
  ops.run_sequential(
    list,
    function(entry, on_done)
      local dir = opts.dir_of(entry)
      if not uv.fs_stat(dir) then
        notes[#notes + 1] = entry.name .. ": not cloned"
        on_done(true)
        return
      end
      ops.check_removable(dir, function(safe, reason)
        if not safe then
          notes[#notes + 1] = ("%s: left alone (%s)"):format(entry.name, reason or "dirty or ahead")
          on_done(true)
          return
        end
        ops.pull_one(dir, function(ok, err, changed)
          if opts.changed then
            opts.changed(dir)
          end
          if ok then
            notes[#notes + 1] = entry.name .. (changed and ": pulled" or ": up to date")
          end
          on_done(ok, err)
        end)
      end)
    end,
    name_of,
    function(_, failed)
      report(notes, failed, "pull")
    end
  )
end

return M
