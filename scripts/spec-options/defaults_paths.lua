-- luacheck: globals vim arg
-- Print every option path of a plugin's config/DEFAULTS.lua, one per line:
--   <dotted.path><TAB><type><TAB><compact value>
-- Dict-like tables are descended into, lists/empty tables/functions are leaves.
--
-- usage: nvim --headless -u NONE -l defaults_paths.lua <plugin-repo-dir> <lib.nvim-dir>
local repo, libnvim = arg[1], arg[2]
local found = vim.fn.glob(repo .. "/lua/*/config/DEFAULTS.lua", false, true)
if #found == 0 then
  print("NO_DEFAULTS_FILE")
  return
end
package.path = table.concat({
  repo .. "/lua/?.lua",
  repo .. "/lua/?/init.lua",
  libnvim .. "/lua/?.lua",
  libnvim .. "/lua/?/init.lua",
  package.path,
}, ";")
vim.opt.rtp:prepend(repo)
vim.opt.rtp:prepend(libnvim)

local ok, defaults = pcall(dofile, found[1])
if not ok then
  print("LOAD_ERROR\t" .. tostring(defaults))
  return
end
if type(defaults) == "function" then
  local ok2, res = pcall(defaults)
  defaults = ok2 and res or nil
end
if type(defaults) ~= "table" then
  print("NOT_A_TABLE\t" .. type(defaults))
  return
end

local function is_list(t)
  return #t > 0 and vim.tbl_count(t) == #t
end

local function compact(v)
  local s = vim.inspect(v, { newline = " ", indent = "" })
  s = s:gsub("%s+", " ")
  if #s > 90 then
    s = s:sub(1, 87) .. "..."
  end
  return s
end

local function walk(t, prefix)
  local keys = vim.tbl_keys(t)
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)
  for _, k in ipairs(keys) do
    local v = t[k]
    local path = prefix == "" and tostring(k) or (prefix .. "." .. tostring(k))
    if type(v) == "table" and next(v) ~= nil and not is_list(v) then
      print(path .. "\ttable")
      walk(v, path)
    else
      print(path .. "\t" .. type(v) .. "\t" .. compact(v))
    end
  end
end

walk(defaults, "")
