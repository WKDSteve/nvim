-- TESTS/autocmd_docs/all_args_spec.lua -- the arguments of `:LibAutocmdDocsAll [--dry-run] [dir]`: a directory
-- with an escaped space stays one directory, `$REPOS_DIR` (offered by the completion) is expanded, and a second
-- directory is refused. `write_all` is replaced: nothing is written.

---@param H table
return function(H)
  local eq = H.eq
  local docs = require("lib.nvim.bindings.autocmd").docs

  local dir = H.tmpdir()
  local real_write, real_notify, real_repos = docs.write_all, vim.notify, vim.env.REPOS_DIR
  local under, messages = {}, {}
  docs.write_all = function(opts)
    under[#under + 1] = vim.fs.normalize(opts.under):gsub("/+$", "")
    return {}
  end
  vim.notify = function(msg)
    messages[#messages + 1] = tostring(msg)
  end

  local ok_run, err = pcall(function()
    vim.env.REPOS_DIR = dir
    require("bindings.usrcmds.autocmd_docs").enable()

    vim.cmd("LibAutocmdDocsAll --dry-run " .. (dir .. "/with space"):gsub(" ", "\\ "))
    eq(under[1], vim.fs.normalize(dir .. "/with space"), "an escaped space does not split the path")

    vim.cmd("LibAutocmdDocsAll $REPOS_DIR")
    eq(under[2], vim.fs.normalize(dir), "$REPOS_DIR is the directory it names")

    messages = {}
    vim.cmd("LibAutocmdDocsAll " .. dir .. "/a " .. dir .. "/b")
    eq(#under, 2, "two directories: nothing is written")
    H.ok(
      table.concat(messages, "\n"):find("one directory", 1, true) ~= nil,
      "two directories: the reason is said"
    )

    vim.fn.mkdir(dir .. "/sp ace", "p")
    local offered = vim.fn.getcompletion("LibAutocmdDocsAll " .. dir .. "/sp", "cmdline")
    H.ok(#offered == 1 and offered[1]:find("sp\\ ace", 1, true) ~= nil, "completion escapes spaces")
  end)

  docs.write_all, vim.notify, vim.env.REPOS_DIR = real_write, real_notify, real_repos
  if not ok_run then
    error(err, 0)
  end
end
