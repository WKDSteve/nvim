---@module 'config.ui_open'
--- Works around a Windows bug: core's vim.ui.open() hands URLs to cmd.exe
--- unquoted when they contain `&` but no whitespace (e.g. "...?id=x&y=z"),
--- and cmd.exe silently truncates at the bare `&`. Full mechanic + why this
--- used to replace _get_open_cmd() wholesale (and no longer does -- filesystem
--- paths keep core's own launcher):
--- wkdbook-Neovim/nvim-lua-api/LuaModule-vim.ui.md#windows-bug-in-urls-wird-von-cmdexe-abgeschnitten
---
--- The launcher is `rundll32 url.dll,FileProtocolHandler` (ShellExecute
--- in-process: `?`, `&`, `%xx` and long URLs arrive intact). It used to be
--- `explorer.exe`, which is a folder browser, not an opener: given a URL with
--- `?`, `&` or a `%xx` escape it takes the argument for a path pattern, drops
--- it and opens the Documents folder instead -- in a hidden window, because
--- Neovim starts children hidden -- while exiting 1 exactly as on success.
--- That was the "a link sometimes opens no tab" bug (measured 2026-10-14
--- against Chrome: `https://x/plain` opened; `https://x/?q=1`,
--- `https://x/a&b=1` and `https://x/a%3Fq=1` opened nothing and each left an
--- explorer.exe host process with a hidden "Documents" window behind).
---
--- Paths have the same problem: core starts `cmd.exe /c start "" <path>`, and
--- an `&` in a name without a blank ends the path there; what follows is read
--- as a command. They go to `rundll32` too, on the workstation to
--- `explorer.exe`, which opens files and folders as named (only addresses are
--- beyond it). A call that names its own launcher (`opt.cmd`) is left alone.

local env = require("lib.nvim.system.env")
local machine = require("machine")

---@class config.ui_open.Debug
---@field orig_open fun(path: string, opt?: table): vim.SystemObj?, string? # core vim.ui.open before setup()

---@class config.ui_open
---@field _debug? config.ui_open.Debug # set by setup() on Windows; inspection only
local M = {}

---The wrapper setup() put into `vim.ui.open`, so a second call can tell that
---it is still in place.
---@type function?
local installed

---Whether `target` is a URL/URI rather than a filesystem path. Requires a
---scheme of at least two characters so a Windows drive letter ("C:\...")
---is never mistaken for one.
---@param target string
---@return boolean
local function is_url(target)
  return target:match("^%a[%w+.-]+:") ~= nil
end

---@param name string
---@return string[]
local function launcher(name)
  local root = (vim.env.SystemRoot or "C:\\Windows"):gsub("/", "\\")
  if name == "explorer" then
    return { root .. "\\explorer.exe" }
  end
  return { root .. "\\System32\\rundll32.exe", "url.dll,FileProtocolHandler" }
end

---Explorer splits its command line at commas, and libuv only quotes an argument
---with a blank in it: `a,b` opened the Documents folder. So the quotes are ours.
---@param full string  absolute, with backslashes
---@return vim.SystemObj?
---@return string? err
local function open_in_explorer(full)
  local name = full:gsub("\\+$", "")
  -- a drive keeps its backslash, and it must not stand before the closing quote
  local arg = name:match("^%a:$") and (name .. "\\") or ('"' .. name .. '"')
  local handle, err
  handle, err = vim.uv.spawn(launcher("explorer")[1], {
    args = { arg },
    verbatim = true,
    detached = true,
  }, function()
    if handle and not handle:is_closing() then
      handle:close()
    end
  end)
  if not handle then
    return nil, tostring(err)
  end
  -- explorer.exe exits 1 on success too, and `gx` would report that as a failure
  ---@diagnostic disable-next-line: return-type-mismatch -- stands in for the job: `gx` only waits for it
  return {
    wait = function()
      return { code = 0, signal = 0, stdout = "", stderr = "" }
    end,
  }
end

---Open the existing file or folder `path` by its own name; `$NAME` is a variable where no such name exists.
---@param path string
---@return vim.SystemObj?
---@return string? err
local function open_path(path)
  local full = vim.fn.fnamemodify(path, ":p")
  if not vim.uv.fs_stat(full) then
    -- a name that is there wins; only then `$NAME` in it is a variable, as in core
    full = vim.fn.fnamemodify(vim.fs.normalize(path), ":p")
    if not vim.uv.fs_stat(full) then
      return nil, "no such file or folder: " .. path
    end
  end
  full = full:gsub("/", "\\")
  if machine.is("workstation") then
    return open_in_explorer(full)
  end
  local cmd = launcher("rundll32")
  cmd[#cmd + 1] = full
  local ok, job = pcall(vim.system, cmd, { text = true, detach = true })
  if not ok then
    return nil, tostring(job)
  end
  return job
end

---@return nil
function M.setup()
  if not env.get().is_windows then
    return
  end
  -- Idempotent: a config reload runs setup() again (startup/init.lua allows
  -- re-registering phases). Wrapping again would stack a second wrapper on
  -- our own and leave `_debug.orig_open` pointing at the first one (this
  -- file) instead of core's function -- the very misreading `_debug` exists
  -- to prevent.
  if installed ~= nil and vim.ui.open == installed then
    return
  end

  local orig_open = vim.ui.open
  -- Deliberate override, and the point of this module: core's `vim.ui.open`
  -- stays reachable as `orig_open`, and all but paths still end up there. LuaLS
  -- reports any write to a `vim.*` field it already types.
  ---@diagnostic disable-next-line: duplicate-set-field
  vim.ui.open = function(target, opt)
    if type(target) == "string" and target ~= "" and not (opt and opt.cmd) then
      if not is_url(target) then
        return open_path(target)
      end
      opt = vim.tbl_extend("force", opt or {}, { cmd = launcher("rundll32") })
    end
    return orig_open(target, opt)
  end
  installed = vim.ui.open
  -- Debug handle only, deliberately inside a table: runtime-analysis'
  -- telemetry wraps every function-valued field of a `config.*` module (only
  -- top-level fields, no recursion into tables). A top-level `M._orig_open`
  -- therefore read back as a telemetry wrapper in a live session and looked
  -- like a second setup(). The truth is the upvalue chain of vim.ui.open.
  M._debug = { orig_open = orig_open }
end

return M
