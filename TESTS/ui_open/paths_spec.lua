-- TESTS/ui_open/paths_spec.lua -- on Windows a file or folder is handed to one program as one argument, never to
-- cmd.exe, which reads what follows an `&` in a name as a command. Nothing is started:
-- `vim.system` and `vim.uv.spawn` are replaced.

return function(H)
  local eq, ok = H.eq, H.ok

  if vim.fn.has("win32") ~= 1 then
    print("n/a  config/ui_open.lua only acts on Windows")
    return
  end

  local core_open, core_system, core_spawn = vim.ui.open, vim.system, vim.uv.spawn
  local dir = vim.fs.normalize(vim.fn.tempname())
  vim.fn.mkdir(dir, "p")
  local file = dir .. "/a&b,c.txt"
  vim.fn.writefile({ "x" }, file)
  local loaded = { package.loaded["config.ui_open"], package.loaded["machine"] }

  local done, err = pcall(function()
    for _, role in ipairs({ "default", "workstation" }) do
      vim.ui.open = core_open
      package.loaded["config.ui_open"] = nil
      package.loaded["machine"] = {
        is = function(name)
          return name == role
        end,
      }
      require("config.ui_open").setup()

      local seen = {}
      vim.system = function(cmd)
        seen[#seen + 1] = cmd
        return {
          wait = function()
            return { code = 1 }
          end,
        }
      end

      ---@diagnostic disable-next-line: duplicate-set-field -- a stand-in, put back below
      vim.uv.spawn = function(program, opts)
        seen[#seen + 1] = { program, opts.args[1] }
        eq(opts.verbatim, true, "explorer.exe gets the quotes as written")
        return {}
      end

      local job, why = vim.ui.open(file)
      eq(why, nil, role .. ": no error")
      eq(#seen, 1, role .. ": one program")
      local program = vim.fs.basename((seen[1][1]:gsub("\\", "/"))):lower()
      eq(
        program,
        role == "workstation" and "explorer.exe" or "rundll32.exe",
        role .. ": the program"
      )
      local name = file:gsub("/", "\\")
      -- explorer.exe splits at a comma outside quotes
      local want = role == "workstation" and ('"' .. name .. '"') or name
      eq(seen[1][#seen[1]], want, role .. ": the whole name is one argument")
      if role == "workstation" then
        eq(job and job:wait(10).code, 0, "explorer.exe exits 1 on success; gx must not report it")
      end

      job, why = vim.ui.open(dir .. "/missing&x.txt")
      eq(job, nil, role .. ": a missing file starts nothing")
      ok(tostring(why):find("no such file", 1, true) ~= nil, role .. ": and says so")
      eq(#seen, 1, role .. ": still one program")

      vim.ui.open("https://example.com/?a=1&b=2")
      eq(
        seen[2][#seen[2]],
        "https://example.com/?a=1&b=2",
        role .. ": an address arrives unchanged"
      )
      ok(
        seen[2][1]:lower():find("rundll32.exe", 1, true) ~= nil,
        role .. ": addresses go to rundll32"
      )

      vim.ui.open(file, { cmd = { "my-viewer" } })
      eq(seen[3][1], "my-viewer", role .. ": a launcher named by the caller is kept")

      vim.env.UI_OPEN_SPEC = dir
      vim.ui.open("$UI_OPEN_SPEC/a&b,c.txt")
      eq(seen[4] and seen[4][#seen[4]], want, role .. ": a variable in the path is expanded")
      vim.fn.mkdir(dir .. "/$UI_OPEN_SPEC", "p")
      vim.ui.open(dir .. "/$UI_OPEN_SPEC")
      ok(
        seen[5] ~= nil and seen[5][#seen[5]]:find("$UI_OPEN_SPEC", 1, true) ~= nil,
        role .. ": a folder really called $NAME is opened as itself"
      )
    end
  end)

  vim.ui.open, vim.system, vim.uv.spawn = core_open, core_system, core_spawn
  package.loaded["config.ui_open"], package.loaded["machine"] = loaded[1], loaded[2]
  vim.env.UI_OPEN_SPEC = nil
  vim.fn.delete(dir, "rf")
  if not done then
    error(err, 0)
  end
end
