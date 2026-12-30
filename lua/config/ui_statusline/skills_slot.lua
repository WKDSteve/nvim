---@module 'config.ui_statusline.skills_slot'
--- The text of the personal `expand` slot (ui.slots, kind `expand`) that lists
--- the Claude Code skills at hand, shown as one foldable float next to the
--- acronyms (config/ui_statusline/acronyms_slot.lua).
---
--- Read anew each time from the `SKILL.md` files, so a new or renamed skill
--- shows up without a list to maintain. Three places are read: the skills of
--- the project of the working directory (`.claude/skills` upwards), those of
--- WKDBook-Tricentis (below `$REPOS_DIR`) and the personal ones
--- (`~/.claude/skills`). In each group the skills with the prefix `wkd-` (the
--- maintainer's own) come first. A place that is not there is left out; when
--- none has a skill the function raises a plain message, which the slot reports
--- instead of opening an empty float.

local M = {}

--- Widest line of a description.
M.width = 90

--- The folder of the personal skills.
M.personal = "~/.claude/skills"

---@class Config.SkillsSlot.Skill
---@field name string
---@field description string
---@field hint string # `argument-hint`, "" when there is none

--- The value of a one-line front matter field, without its quotes.
---@param line string
---@param key string
---@return string|nil
local function field(line, key)
  local value = line:match("^" .. vim.pesc(key) .. ":%s*(.-)%s*$")
  if not value then
    return nil
  end
  return value:match('^"(.*)"$') or value:match("^'(.*)'$") or value
end

--- Front matter of a `SKILL.md`; nil when the file has none or cannot be read.
---@param path string
---@param folder string # the name when the front matter gives none
---@return Config.SkillsSlot.Skill|nil
function M.parse(path, folder)
  local ok, lines = pcall(vim.fn.readfile, path, "", 40)
  if not ok or not lines[1] or not lines[1]:match("^%-%-%-%s*$") then
    return nil
  end
  local skill = { name = folder, description = "", hint = "" }
  for i = 2, #lines do
    local line = lines[i]
    if line:match("^%-%-%-%s*$") then
      break
    end
    skill.name = field(line, "name") or skill.name
    skill.description = field(line, "description") or skill.description
    skill.hint = field(line, "argument-hint") or skill.hint
  end
  return skill
end

--- The skills of one folder, the own ones (`wkd-`) first, then by name.
---@param dir string
---@return Config.SkillsSlot.Skill[]
function M.read(dir)
  local skills = {}
  for _, path in ipairs(vim.fn.globpath(dir, "*/SKILL.md", true, true)) do
    skills[#skills + 1] = M.parse(path, vim.fs.basename(vim.fs.dirname(path)))
  end
  local function own(skill)
    return vim.startswith(skill.name, "wkd-")
  end
  table.sort(skills, function(a, b)
    if own(a) ~= own(b) then
      return own(a)
    end
    return a.name < b.name
  end)
  return skills
end

--- `text` in lines of at most `width` cells, broken at spaces.
---@param text string
---@param width integer
---@return string[]
local function wrap(text, width)
  local out, line = {}, ""
  for word in text:gmatch("%S+") do
    local joined = line == "" and word or (line .. " " .. word)
    if line ~= "" and vim.fn.strdisplaywidth(joined) > width then
      out[#out + 1] = line
      line = word
    else
      line = joined
    end
  end
  if line ~= "" then
    out[#out + 1] = line
  end
  return out
end

--- Where skills are read from, in display order, each folder once.
---@return { title: string, dir: string }[]
function M.sources()
  local found = {}
  local personal = vim.fs.normalize(M.personal)
  local project = vim.fs.find(".claude/skills", { upward = true, type = "directory" })[1]
  -- Below the home folder the search ends at the personal skills: those are no project's.
  if project and vim.uv.fs_realpath(project) ~= vim.uv.fs_realpath(personal) then
    found[1] = { title = "This project", dir = project }
  end
  local root = vim.env.REPOS_DIR
  if root and root ~= "" then
    found[#found + 1] = {
      title = "WKDBook-Tricentis",
      dir = vim.fs.joinpath(root, "WKDBook-Tricentis", ".claude/skills"),
    }
  end
  found[#found + 1] = { title = "Everywhere", dir = personal }

  local out, seen = {}, {}
  for _, source in ipairs(found) do
    local real = vim.uv.fs_realpath(source.dir)
    if real and not seen[real] then
      seen[real] = true
      out[#out + 1] = source
    end
  end
  return out
end

---@return string[] lines
function M.lines()
  local out = {}
  for _, source in ipairs(M.sources()) do
    local skills = M.read(source.dir)
    if #skills > 0 then
      if #out > 0 then
        vim.list_extend(out, { "", string.rep("─", 40), "" })
      end
      out[#out + 1] = "<< " .. source.title .. " >>"
      for _, skill in ipairs(skills) do
        out[#out + 1] = ""
        out[#out + 1] = vim.trim("## /" .. skill.name .. " " .. skill.hint)
        vim.list_extend(out, wrap(skill.description, M.width))
      end
    end
  end
  if #out == 0 then
    error("skills: no SKILL.md found (~/.claude/skills, .claude/skills of the project)", 0)
  end
  return out
end

return M
