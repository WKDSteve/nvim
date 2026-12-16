-- Live check: the diff.nvim commands of the config exist before the first file buffer. `nvim` without a file, then
-- `:DiffHistory`, `:DiffProfile review` and `:DiffBuffers` as the first commands: each one runs or says what is
-- missing (a message), but never `E492: Not an editor command` -- that would mean the install spec of diff.nvim has
-- no `cmd` entry. After the first file buffer (gitsuite.nvim loads diff.nvim) all three are still there.
-- Hand checklist: ALL/manual-test-checklists/diff.md, section 1 (first two boxes). On CI and without an installed
-- config the sheet is a skip (`config = "user"`).
return {
  id = "nvim-config.diff-commands-before-buffer",
  title = "nvim-config: :DiffHistory, :DiffProfile and :DiffBuffers exist before the first file buffer",
  task = "nvim-config/blaetter-mit-echter-config-diff-nvim-befehle-vor-dem-ersten",
  config = "user",
  sizes = { { rows = 30, cols = 120 } },
  steps = {
    { wait = "package.loaded['lazy'] ~= nil", timeout = 15000, note = "the config is up" },
    {
      expect = "vim.api.nvim_buf_get_name(0) == ''",
      note = "no file buffer yet: nvim was started without a file",
    },
    {
      wait = "vim.fn.exists(':DiffHistory') == 2 and vim.fn.exists(':DiffProfile') == 2 and vim.fn.exists(':DiffBuffers') == 2",
      timeout = 30000,
      note = "all three commands are there before any file was opened (a `cmd` entry of the spec)",
    },
    {
      lua = [[
        vim.opt.shortmess:append("I")
        _G.R = {}
        for _, c in ipairs({ "DiffHistory", "DiffProfile review", "DiffBuffers" }) do
          local ok, err = pcall(vim.cmd, c)
          _G.R[c] = ok and "ran" or tostring(err)
        end
      ]],
      note = "the three commands as the first commands of the session",
    },
    {
      expect = "not (R['DiffHistory']:find('E492') or R['DiffProfile review']:find('E492') or R['DiffBuffers']:find('E492'))",
      note = "none of them is `Not an editor command`",
    },
    {
      lua = [[
        vim.cmd("silent! %bwipeout!")
        vim.cmd("edit " .. vim.fn.fnameescape(vim.fn.getcwd() .. "/README.md"))
      ]],
      note = "the first file buffer",
    },
    {
      wait = "vim.api.nvim_buf_get_name(0):lower():find('readme.md', 1, true) ~= nil",
      timeout = 15000,
      note = "the file is open",
    },
    {
      expect = "vim.fn.exists(':DiffHistory') == 2 and vim.fn.exists(':DiffProfile') == 2 and vim.fn.exists(':DiffBuffers') == 2",
      note = "all three commands are still there after the first file buffer",
    },
  },
}
