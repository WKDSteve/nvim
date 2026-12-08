-- TESTS/sheets/fixtures/prefix_collisions.lua -- the Normal/Visual keys that are the start of a longer key.
--
-- A key that starts a longer one in the same mode makes Neovim wait 'timeoutlen' (1000 ms here) before it fires,
-- unless the map is `nowait`. Nothing shows the wait except the wait itself, so a moved or added key can bring one
-- back unnoticed. `find()` lists every such pair among the global maps and the buffer-local maps of the current
-- buffer; `EXCEPTIONS` holds the pairs that stay on purpose, each with its reason.
--
-- Load it with `dofile(vim.fn.getcwd() .. "/TESTS/sheets/fixtures/prefix_collisions.lua")` while the cwd is the
-- project root. Used by TESTS/sheets/prefix-collisions.sheet.lua (the loaded config) and
-- TESTS/prefix_collisions_spec.lua (the detector itself, on maps it sets).
local M = {}

---"<mode> <lhs>" of a shorter key that may stay a prefix, with the reason.
---@type table<string, string>
M.EXCEPTIONS = {
  ["n gc"] = "Neovim's own comment operator: `gc` waits for a motion anyway, `gcc` is its line form",
  ["x a"] = "textobject start (mini.ai, matchup `a%`): in Visual mode `a` waits for the object anyway",
  ["x i"] = "textobject start (mini.ai, matchup `i%`): in Visual mode `i` waits for the object anyway",
}

---The lhs as the user reads it: the leader written as `<leader>`.
---@param lhs string
---@return string
local function readable(lhs)
  local leader = vim.g.mapleader or "\\"
  if leader ~= "" and lhs:sub(1, #leader) == leader then
    return "<leader>" .. lhs:sub(#leader + 1)
  end
  return lhs
end

---Whether a map takes part: which-key's own trigger maps and `<Plug>` maps are typed by no one.
---@param m table
---@return boolean
local function counts(m)
  if (m.desc or ""):find("^which%-key%-trigger") then
    return false
  end
  return m.lhs:find("^<Plug>") == nil
end

---Every pair in which a key is the start of a longer key of the same mode, as text, sorted.
---@param opts? { modes?: string[], exceptions?: table<string, string>, buf?: integer }
---@return string[]
function M.find(opts)
  opts = opts or {}
  local exceptions = opts.exceptions or M.EXCEPTIONS
  local buf = opts.buf or vim.api.nvim_get_current_buf()
  local out, seen = {}, {}
  for _, mode in ipairs(opts.modes or { "n", "x" }) do
    local maps = {}
    for _, m in ipairs(vim.api.nvim_get_keymap(mode)) do
      maps[#maps + 1] = m
    end
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(buf, mode)) do
      maps[#maps + 1] = m
    end
    for _, short in ipairs(maps) do
      -- `lhsraw` holds the keys as bytes, so the comparison is on keys rather than on how they are spelled.
      local s = short.lhsraw or short.lhs
      if
        counts(short)
        and short.nowait ~= 1
        and not exceptions[mode .. " " .. readable(short.lhs)]
      then
        for _, long in ipairs(maps) do
          local l = long.lhsraw or long.lhs
          if counts(long) and #l > #s and l:sub(1, #s) == s then
            local line = ("%s %s (%s) is the start of %s (%s)"):format(
              mode,
              readable(short.lhs),
              short.desc or short.rhs or "?",
              readable(long.lhs),
              long.desc or long.rhs or "?"
            )
            if not seen[line] then
              seen[line] = true
              out[#out + 1] = line
            end
          end
        end
      end
    end
  end
  table.sort(out)
  return out
end

---`true` when there is no pair; else an error naming every pair, so a failed step says which keys.
---@param opts? { modes?: string[], exceptions?: table<string, string>, buf?: integer }
---@return true
function M.none(opts)
  local found = M.find(opts)
  if #found > 0 then
    -- One line: a sheet's report shows only the first line of an error.
    error("prefix collisions (each waits 'timeoutlen'): " .. table.concat(found, "; "), 0)
  end
  return true
end

return M
