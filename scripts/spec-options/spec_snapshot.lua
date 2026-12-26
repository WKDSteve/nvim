-- Serialises the resolved spec list of `plugins.personal` (from a given
-- worktree) into a stable text form, so two versions of the spec files can be
-- diffed. Functions are compared by stripped bytecode (comments/line numbers
-- do not count), tables by sorted keys.
--
-- usage: nvim --headless -u NONE -l spec_snapshot.lua <worktree> <libnvim> <out>
local root, libnvim, out = arg[1], arg[2], arg[3]
package.path = table.concat({
  root .. "/lua/?.lua",
  root .. "/lua/?/init.lua",
  libnvim .. "/lua/?.lua",
  libnvim .. "/lua/?/init.lua",
  package.path,
}, ";")
vim.opt.rtp:prepend(root)
vim.opt.rtp:prepend(libnvim)

local function hash(s)
  return vim.fn.sha256(s):sub(1, 12)
end

-- Strip Lua comments and collapse whitespace (respects string literals).
local function strip(text)
  local parts, i, n = {}, 1, #text
  while i <= n do
    local c = text:sub(i, i)
    local two = text:sub(i, i + 1)
    if two == "--" then
      local lvl = text:match("^%-%-%[(=*)%[", i)
      if lvl then
        local close = "]" .. lvl .. "]"
        local _, e = text:find(close, i, true)
        i = (e or n) + 1
      else
        local e = text:find("\n", i, true)
        i = e or (n + 1)
      end
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= n do
        local d = text:sub(j, j)
        if d == "\\" then
          j = j + 2
        elseif d == c then
          break
        else
          j = j + 1
        end
      end
      parts[#parts + 1] = text:sub(i, j)
      i = j + 1
    elseif c == "[" and text:match("^%[=*%[", i) then
      local lvl = text:match("^%[(=*)%[", i)
      local close = "]" .. lvl .. "]"
      local _, e = text:find(close, i, true)
      parts[#parts + 1] = text:sub(i, e or n)
      i = (e or n) + 1
    else
      parts[#parts + 1] = c
      i = i + 1
    end
  end
  local flat = table.concat(parts):gsub("%s+", " ")
  -- stylua adds/removes trailing commas when a table turns multi-line
  flat = flat:gsub(", ?([%}%)%]])", "%1")
  flat = flat:gsub(" ([%}%)%]])", "%1"):gsub("([%{%(%[]) ", "%1")
  return flat
end

local function fnhash(f)
  local info = debug.getinfo(f, "S")
  local path = info.source:sub(2)
  local lines = vim.fn.readfile(path)
  local chunk = table.concat(vim.list_slice(lines, info.linedefined, info.lastlinedefined), "\n")
  return hash(strip(chunk))
end

local function ser(v, indent, seen)
  local t = type(v)
  if t == "function" then
    return "fn:" .. fnhash(v)
  elseif t == "table" then
    if seen[v] then
      return "<cycle>"
    end
    seen[v] = true
    local keys = {}
    for k in pairs(v) do
      keys[#keys + 1] = k
    end
    table.sort(keys, function(a, b)
      return tostring(a) < tostring(b)
    end)
    local lines = {}
    for _, k in ipairs(keys) do
      lines[#lines + 1] = indent .. "  " .. tostring(k) .. " = " .. ser(v[k], indent .. "  ", seen)
    end
    seen[v] = nil
    return "{\n" .. table.concat(lines, "\n") .. "\n" .. indent .. "}"
  else
    return t .. ":" .. tostring(v)
  end
end

local specs = require("plugins.personal")
local by = {}
for _, s in ipairs(specs) do
  by[#by + 1] = { name = tostring(s[1]), text = ser(s, "", {}) }
end
table.sort(by, function(a, b)
  return a.name < b.name
end)
local lines = { "count=" .. #by }
for _, e in ipairs(by) do
  lines[#lines + 1] = "### " .. e.name
  lines[#lines + 1] = e.text
end
local f = assert(io.open(out, "w"))
f:write(table.concat(lines, "\n"), "\n")
f:close()
print("wrote " .. out .. " (" .. #by .. " specs)")
