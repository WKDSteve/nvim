-- TESTS/startup/bootstrap_spec.lua -- init.lua on a fresh machine without network or git: when
-- lazy.nvim or lib.nvim cannot be cloned it says what is missing and stops, instead of failing
-- with "module not found". Each case runs init.lua in its own headless Neovim with empty XDG
-- folders, in which every way to start a program is replaced before init.lua is read, so no git
-- (and nothing else) ever runs.

local spec_dir = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
-- absolute: the runner may be started with a relative path, and the child runs in its own folder
local config_root = vim.fs
  .normalize(vim.fn.fnamemodify(vim.fs.dirname(vim.fs.dirname(spec_dir)), ":p"))
  :gsub("/$", "")

-- argv: <mode: "offline"|"nogit"> [plugins to seed: "lazy" "lib"]
local CHILD = [==[
local root, mode = vim.env.BOOT_ROOT, arg[1]
vim.g.clipboard = {
  name = "stub",
  copy = { ["+"] = function() end, ["*"] = function() end },
  paste = { ["+"] = function() return { {}, "v" } end, ["*"] = function() return { {}, "v" } end },
}
local data = vim.fn.stdpath("data")
local function write(path, text)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile({ text }, path)
end
for i = 2, #arg do
  if arg[i] == "lazy" then
    write(data .. "/lazy/lazy.nvim/lua/lazy/init.lua",
      "return { setup = function() error('REACHED_LAZY_SETUP', 0) end }")
  else
    write(data .. "/lazy/lib.nvim/lua/lib/nvim/notify/init.lua",
      "return { create = function() return { warn = function() end, error = function() end } end }")
  end
end

local result = { clones = {}, others = 0, messages = {} }
local function refuse()
  result.others = result.others + 1
  error("a program must not start here")
end
vim.system, vim.uv.spawn, io.popen, os.execute = refuse, refuse, refuse, refuse
vim.fn.jobstart, vim.fn.termopen, vim.fn.systemlist = refuse, refuse, refuse
vim.fn.system = function(argv)
  result.clones[#result.clones + 1] = argv
  if mode == "nogit" then
    error("E475: Invalid value for argument cmd: 'git' is not executable")
  end
  return "fatal: unable to access the repository"
end
vim.notify = function(msg, level)
  result.messages[#result.messages + 1] = { msg = tostring(msg), level = level }
end

vim.opt.rtp = { root, vim.env.VIMRUNTIME }
local ok, err = pcall(dofile, root .. "/init.lua")
result.ok, result.err = ok, not ok and tostring(err) or nil
result.data = data
result.config_loaded = package.loaded["config.lazy"] ~= nil
io.stdout:write("RESULT " .. vim.json.encode(result) .. "\n")
]==]

return function(H)
  local eq, ok, has, lacks = H.eq, H.ok, H.has, H.lacks

  local function start(mode, ...)
    local dir = H.tmpdir()
    H.write(dir .. "/child.lua", CHILD)
    vim.fn.mkdir(dir .. "/repos", "p")
    local run = vim
      .system({
        vim.v.progpath,
        "-n",
        "-i",
        "NONE",
        "--headless",
        "-u",
        "NONE",
        "-l",
        "child.lua",
        mode,
        ...,
      }, {
        cwd = dir,
        text = true,
        env = {
          BOOT_ROOT = config_root,
          XDG_CONFIG_HOME = dir .. "/config",
          XDG_DATA_HOME = dir .. "/data",
          XDG_STATE_HOME = dir .. "/state",
          XDG_CACHE_HOME = dir .. "/cache",
          REPOS_DIR = dir .. "/repos",
          NVIM_APPNAME = "nvim",
          NVIM_MACHINE_ROLE = "default",
          NVIM_KEYMAP_TAP = "",
        },
      })
      :wait(30000)
    local json = (run.stdout or ""):match("RESULT ([^\r\n]+)")
    ok(json, "the child answered: " .. tostring(run.stderr))
    local result = vim.json.decode(json)
    has(vim.fs.normalize(result.data), dir, "the child's data folder is the empty one")
    eq(result.others, 0, "nothing but the two clones is even tried")
    return result
  end

  ---The one message a stopped start shows.
  local function stopped(result)
    eq(result.ok, true, "init.lua ends without an error: " .. tostring(result.err))
    eq(result.config_loaded, false, "...and loads nothing more")
    eq(#result.messages, 1, "one message")
    eq(result.messages[1].level, vim.log.levels.ERROR, "...an error")
    return result.messages[1].msg
  end

  for _, mode in ipairs({ "offline", "nogit" }) do
    local result = start(mode)
    eq(#result.clones, 2, mode .. ": each clone is tried once")
    local msg = stopped(result)
    has(msg, "missing: lazy.nvim, lib.nvim", mode .. ": the message names what is missing")
    has(msg, "git clone", "...and says what to do")
    has(msg, "restart", "...and then")
  end

  local result = start("offline", "lazy")
  eq(#result.clones, 1, "only the missing one is cloned")
  local msg = stopped(result)
  has(msg, "missing: lib.nvim (", "only lib.nvim is missing")
  lacks(msg, "lazy.nvim.git", "...lazy.nvim is not")

  result = start("offline", "lazy", "lib")
  eq(#result.clones, 0, "with both there nothing is cloned")
  eq(result.err, "REACHED_LAZY_SETUP", "...and init.lua goes on to lazy's setup")
  eq(result.messages, {}, "...without a message")
end
