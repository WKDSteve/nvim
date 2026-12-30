-- TESTS/cdx/setup_skills_spec.lua -- both setup-claude-code scripts roll the versioned skills (docs/NOTES/CDX/skills/<name>/
-- SKILL.md) out to ~/.claude/skills/<name>: a link, or a copy where no link is possible. A foreign skill of the same
-- name is moved aside, never overwritten without a backup; a second run changes nothing that matters. The step is cut out
-- of each script and run on its own (bash under `set -euo pipefail`, PowerShell under ErrorActionPreference Stop)
-- against a temp home.

return function(H)
  local ok, eq, has = H.ok, H.eq, H.has

  -- From this file, not stdpath("config"): in a worktree that is the main checkout.
  local spec = debug.getinfo(1, "S").source:sub(2)
  local root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.fn.fnamemodify(spec, ":p")))))
  local cdx = root .. "/docs/NOTES/CDX"

  -- Every versioned skill is a folder with a SKILL.md whose front matter names the folder.
  local n_skills = 0
  for name, kind in vim.fs.dir(cdx .. "/skills") do
    if kind == "directory" then
      n_skills = n_skills + 1
      local text = H.read(cdx .. "/skills/" .. name .. "/SKILL.md") or ""
      has(
        text,
        "name: " .. name .. "\n",
        name .. ": the front matter names the skill after its folder"
      )
    end
  end
  ok(
    vim.uv.fs_stat(cdx .. "/skills/wkd-lua-nvim/SKILL.md") ~= nil,
    "the wkd-lua-nvim skill has a versioned source"
  )
  ok(n_skills >= 3, "the versioned skills are found")

  local function cut(body, from, to)
    local s = body:find(from, 1, true)
    ok(s, "the step starts with " .. from)
    local e = body:find(to, s or 1, true)
    ok(e, "the step ends before " .. to)
    return body:sub(s or 1, (e or #body) - 1)
  end
  local ps1 = H.read(cdx .. "/setup-claude-code.ps1") or ""
  local sh = H.read(cdx .. "/setup-claude-code.sh") or ""
  local blocks = {
    sh = cut(sh, "# The versioned skills", "# The vault hooks"),
    ps1 = cut(ps1, "# --- ~/.claude/skills", "# --- LuaLS-Config"),
  }

  local base = vim.fs.normalize(H.tmpdir())
  local n = 0
  -- A fresh folder of scripts and skills and a fresh home per run.
  local function fixture()
    n = n + 1
    local dir = base .. "/case" .. n
    local home = dir .. "/home"
    vim.fn.mkdir(home .. "/.claude", "p")
    H.write(dir .. "/cdx/skills/alpha/SKILL.md", "---\nname: alpha\n---\nsource text\n")
    return dir, home
  end

  local runners = {}
  local bash = vim.fn.has("win32") == 1 and "C:/Program Files/Git/bin/bash.exe"
    or vim.fn.exepath("bash")
  if bash ~= "" and vim.fn.executable(bash) == 1 then
    runners.sh = function(dir, home)
      local file = dir .. "/cdx/step.sh"
      H.write(
        file,
        ("set -euo pipefail\nSCRIPT_DIR='%s/cdx'\nHOME='%s'\n%s"):format(dir, home, blocks.sh)
      )
      return { bash, file }
    end
  else
    print("  n/a  no POSIX bash: the sh step is not run")
  end
  local pwsh = vim.fn.executable("pwsh") == 1 and "pwsh"
    or vim.fn.executable("powershell") == 1 and "powershell"
  if pwsh then
    runners.ps1 = function(dir, home)
      local file = dir .. "/cdx/step.ps1"
      H.write(
        file,
        ("$ErrorActionPreference = 'Stop'\n$claudeDir = '%s/.claude'\n%s\n"):format(
          home,
          blocks.ps1
        )
      )
      return { pwsh, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", file }
    end
  else
    print("  n/a  no PowerShell: the ps1 step is not run")
  end

  for kind, argv_of in pairs(runners) do
    local dir, home = fixture()
    local function run()
      local res = vim.system(argv_of(dir, home), { cwd = dir, text = true }):wait()
      local out = (res.stdout or "") .. (res.stderr or "")
      eq(res.code, 0, kind .. ": the step never fails the setup: " .. out)
      return out
    end
    local installed = home .. "/.claude/skills/alpha/SKILL.md"

    run()
    eq(
      H.read(installed),
      "---\nname: alpha\n---\nsource text\n",
      kind .. ": the skill is rolled out"
    )

    -- a second run keeps it, no backup is made of an identical copy
    run()
    eq(H.read(installed), "---\nname: alpha\n---\nsource text\n", kind .. ": a second run keeps it")
    eq(
      #vim.fn.glob(home .. "/.claude/skills/alpha.bak-*", false, true),
      0,
      kind .. ": no backup of what is already the source"
    )

    -- a foreign skill of the same name: moved aside with its text, the source takes its place
    vim.fn.delete(home .. "/.claude/skills/alpha", "rf")
    H.write(installed, "---\nname: alpha\n---\nmy own text\n")
    run()
    eq(
      H.read(installed),
      "---\nname: alpha\n---\nsource text\n",
      kind .. ": the source replaces a foreign skill"
    )
    local backups = vim.fn.glob(home .. "/.claude/skills/alpha.bak-*", false, true)
    backups = backups or {}
    eq(#backups, 1, kind .. ": the foreign skill is kept as a backup")
    eq(
      H.read(backups[1] .. "/SKILL.md"),
      "---\nname: alpha\n---\nmy own text\n",
      kind .. ": the backup holds the foreign text"
    )
  end
end
