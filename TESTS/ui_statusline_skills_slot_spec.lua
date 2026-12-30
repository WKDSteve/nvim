-- TESTS/ui_statusline_skills_slot_spec.lua -- the text of the personal slot that lists the Claude Code skills
-- (config/ui_statusline/skills_slot.lua): name, argument hint and description come from the front matter, the own
-- skills (`wkd-`) stand first, a folder is shown once, and nothing found is a message, not an empty float.

return function(H)
  local eq, ok = H.eq, H.ok
  local slot = require("config.ui_statusline.skills_slot")
  local base = vim.fs.normalize(vim.uv.fs_realpath(H.tmpdir()))

  local function skill(dir, name, front)
    H.write(("%s/%s/SKILL.md"):format(dir, name), "---\n" .. front .. "\n---\n\n# Text\nname: no\n")
  end

  -- one file: quotes go, a colon in the text stays, the body is not read
  skill(
    base .. "/one",
    "wkd-a",
    'name: wkd-a\ndescription: Does it: "now".\nargument-hint: "[x] <y>"'
  )
  eq(
    slot.parse(base .. "/one/wkd-a/SKILL.md", "wkd-a"),
    { name = "wkd-a", description = 'Does it: "now".', hint = "[x] <y>" },
    "front matter fields"
  )
  H.write(base .. "/one/plain/SKILL.md", "# no front matter\n")
  eq(
    slot.parse(base .. "/one/plain/SKILL.md", "plain"),
    nil,
    "a file without front matter is no skill"
  )
  eq(slot.parse(base .. "/one/gone/SKILL.md", "gone"), nil, "a missing file is no skill")

  -- the own ones first, then by name
  skill(base .. "/two", "alpha", "name: alpha\ndescription: a")
  skill(base .. "/two", "wkd-z", "name: wkd-z\ndescription: z")
  skill(base .. "/two", "wkd-b", "description: " .. ("word "):rep(60))
  local names = vim.tbl_map(function(s)
    return s.name
  end, slot.read(base .. "/two"))
  eq(
    names,
    { "wkd-b", "wkd-z", "alpha" },
    "own skills first; the folder names a skill without a name"
  )

  -- the whole text, with places of the test in stead of the real ones
  local sources = slot.sources
  slot.sources = function()
    return { { title = "Two", dir = base .. "/two" }, { title = "Empty", dir = base .. "/none" } }
  end
  local lines = slot.lines()
  eq(lines[1], "<< Two >>", "a header names the place")
  ok(vim.tbl_contains(lines, "## /wkd-z"), "a skill is shown the way it is typed")
  ok(not vim.tbl_contains(lines, "<< Empty >>"), "a place without skills has no header")
  for _, line in ipairs(lines) do
    ok(vim.fn.strdisplaywidth(line) <= slot.width, "a long description is wrapped")
  end
  slot.sources = function()
    return {}
  end
  local fine, err = pcall(slot.lines)
  slot.sources = sources
  eq(fine, false, "no skill anywhere raises")
  ok(tostring(err):match("^skills: no SKILL.md found"), "with a plain message")

  -- the places: the project is found from a folder below it, and WKDBook as the project is listed once
  local cwd, repos = vim.fn.getcwd(), vim.env.REPOS_DIR
  local book = base .. "/repos/WKDBook-Tricentis"
  skill(book .. "/.claude/skills", "wkd-c", "name: wkd-c\ndescription: c")
  vim.fn.mkdir(book .. "/Cases/1/.claude", "p") -- a nearer .claude without skills does not hide it
  vim.env.REPOS_DIR = base .. "/repos"
  vim.cmd.cd(vim.fn.fnameescape(book .. "/Cases/1"))
  local found = slot.sources()
  vim.cmd.cd(vim.fn.fnameescape(cwd))
  local outside = slot.sources()
  -- below the home folder the way up ends at the personal skills: they are not "this project"
  local personal = slot.personal
  slot.personal = base .. "/home/.claude/skills"
  skill(slot.personal, "wkd-d", "name: wkd-d\ndescription: d")
  vim.fn.mkdir(base .. "/home/work", "p")
  vim.cmd.cd(vim.fn.fnameescape(base .. "/home/work"))
  local at_home = vim.tbl_map(function(source)
    return source.title
  end, slot.sources())
  vim.cmd.cd(vim.fn.fnameescape(cwd))
  slot.personal = personal
  eq(at_home, { "WKDBook-Tricentis", "Everywhere" }, "the personal skills keep their own header")
  vim.env.REPOS_DIR = repos
  eq(found[1].title, "This project", "the skills of the project")
  local n = 0
  for _, source in ipairs(found) do
    if vim.fs.normalize(vim.uv.fs_realpath(source.dir)) == book .. "/.claude/skills" then
      n = n + 1
    end
  end
  eq(n, 1, "one folder is listed once")
  ok(
    vim.iter(outside):any(function(source)
      return source.title == "WKDBook-Tricentis"
    end),
    "outside of it WKDBook has its own group"
  )
end
