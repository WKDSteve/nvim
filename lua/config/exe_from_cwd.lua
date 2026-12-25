---@module 'config.exe_from_cwd'
--- Windows looks for a program in the current directory before `PATH`. With a project open that is the project: a
--- `node.exe` or `node.cmd` in it would run as soon as a formatter or a linter starts `node`. This variable switches
--- that off, for Neovim (libuv) and for `cmd.exe` in everything it starts. A program in the current
--- directory is then started as `.\name`, as in PowerShell.

local M = {}

---Called first thing in init.lua, before anything is started. A value that is there already is left alone.
---@return nil
function M.setup()
  if vim.fn.has("win32") == 1 and vim.env.NoDefaultCurrentDirectoryInExePath == nil then
    vim.env.NoDefaultCurrentDirectoryInExePath = "1"
  end
end

return M
