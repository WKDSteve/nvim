-- TESTS/cdx/setup_snapshot_dir_spec.lua -- setup-claude-code.ps1 puts TESTING_SNAPSHOT_DIR on the local fixed drive
-- other than the system drive with the most free room (<X>:\testing-snap), and leaves it unset when there is none.
-- Select-SnapshotBase is cut out of the script and fed fake Win32_LogicalDisk rows.

return function(H)
  local eq, ok, has = H.eq, H.ok, H.has
  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local ps1 = H.read(root .. "/docs/NOTES/CDX/setup-claude-code.ps1") or ""
  has(ps1, "Set-UserEnvVar -name 'TESTING_SNAPSHOT_DIR'", "the script sets the variable")
  local s = ps1:find("function Select-SnapshotBase", 1, true)
  ok(s, "the script defines Select-SnapshotBase")
  local e = ps1:find("\n}\n", s, true) or ps1:find("\r\n}\r\n", s, true)
  ok(e, "the function ends")
  local fn = ps1:sub(s or 1, (e or #ps1) + 2)

  if vim.fn.executable("pwsh") ~= 1 then
    print("  n/a  pwsh missing: the function is not run")
    return
  end
  ---@param rows string PowerShell array of fake drives
  local function pick(rows)
    local cmd = fn
      .. "\n$r = Select-SnapshotBase @("
      .. rows
      .. ") 'C:'; if ($null -eq $r) { 'NONE' } else { $r }"
    local done = vim
      .system({ "pwsh", "-NoProfile", "-NonInteractive", "-Command", cmd }, { text = true })
      :wait(60000)
    eq(done.code, 0, tostring(done.stderr))
    return vim.trim((done.stdout:gsub("\r", "")))
  end
  local function d(id, typ, free)
    return ("[pscustomobject]@{DeviceID='%s'; DriveType=%d; FreeSpace=%d}"):format(id, typ, free)
  end
  eq(
    pick(table.concat({ d("C:", 3, 900), d("B:", 3, 136), d("D:", 3, 873), d("E:", 2, 5000) }, ",")),
    [[D:\testing-snap]],
    "the local fixed drive with the most room; the system drive and removable drives do not count"
  )
  eq(
    pick(table.concat({ d("C:", 3, 900), d("Z:", 4, 9000) }, ",")),
    "NONE",
    "no other local drive: unset"
  )
end
