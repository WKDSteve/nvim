-- TESTS/prefix_collisions_spec.lua -- the detector of TESTS/sheets/fixtures/prefix_collisions.lua on maps this spec
-- sets: it reports a key that is the start of a longer one (global and buffer-local), names both descriptions, keeps
-- the listed exceptions out, and leaves `nowait` keys and keys of another mode alone. The loaded config itself is
-- checked by TESTS/sheets/prefix-collisions.sheet.lua.

return function(H)
  local eq, ok = H.eq, H.ok
  local here = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
  local P = dofile(here .. "/sheets/fixtures/prefix_collisions.lua")
  local set, del = vim.keymap.set, vim.keymap.del
  local old_leader = vim.g.mapleader
  vim.g.mapleader = " "

  ---Only the lines of this spec's keys (`zq…`), so maps of the test editor do not count.
  ---@param opts? table
  ---@return string[]
  local function mine(opts)
    return vim.tbl_filter(function(line)
      return line:find("zq", 1, true) ~= nil
    end, P.find(opts))
  end

  local good, failure = pcall(function()
    eq(mine(), {}, "no planted key yet, nothing reported")

    set("n", "<leader>zq", "<Nop>", { desc = "short one" })
    set("n", "<leader>zqa", "<Nop>", { desc = "long one" })
    eq(
      mine(),
      { "n <leader>zq (short one) is the start of <leader>zqa (long one)" },
      "a key that starts a longer one is reported, with both descriptions"
    )
    ok(not pcall(P.none, {}), "none() fails while a pair is there")

    eq(
      mine({ exceptions = { ["n <leader>zq"] = "planted" } }),
      {},
      "an exception keeps exactly its pair out"
    )

    set("n", "<leader>zq", "<Nop>", { desc = "short one", nowait = true })
    eq(mine(), {}, "a nowait key does not wait, so it is no collision")
    del("n", "<leader>zqa")
    del("n", "<leader>zq")

    set("x", "zq", "<Nop>", { desc = "visual" })
    set("n", "zqb", "<Nop>", { desc = "normal" })
    eq(mine(), {}, "keys of different modes do not collide")
    del("x", "zq")
    del("n", "zqb")

    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_keymap(buf, "n", "zqc", "<Nop>", { desc = "buffer one" })
    set("n", "zq", "<Nop>", { desc = "global one" })
    eq(
      mine({ buf = buf }),
      { "n zq (global one) is the start of zqc (buffer one)" },
      "a buffer-local key counts against the global ones"
    )
    del("n", "zq")
    vim.api.nvim_buf_delete(buf, { force = true })
  end)
  vim.g.mapleader = old_leader
  assert(good, failure)
end
