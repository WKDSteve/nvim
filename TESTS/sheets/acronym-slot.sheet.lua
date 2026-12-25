-- The acronym slot of this config (task nvim-config/abnahme-runde-nvim-config-im-echten-editor, section "Akronym-Slot
-- zeigt Terminologie.md und das Tosca-Cheatsheet"): `<leader>_9` opens a float with the four acronym files, each under
-- its header, the key again, `q` and `<Esc>` close it, and a file that is missing is named at the end.
-- Not `config = "user"`: the sheet takes the slot table from the config's own `config.ui_statusline` (its options are
-- read, the rest of that setup does not run) and hands it to ui.nvim. The files are made up and lie in the child's
-- sandbox, which `$REPOS_DIR` names from then on: nothing of the real WKDBook-Tricentis is read or shown.
-- ui.nvim and lib.nvim come from the checkouts below `$REPOS_DIR`; without them the sheet is a reported skip.
-- Slot 9 ever since the slot exists (lua/config/ui_statusline/init.lua, `[9]`): `ui.slots`' `add` fills from 1.
-- DRAFT (2026-12-25): never run yet.
return {
  id = "nvim-config.acronym-slot",
  title = "nvim-config: <leader>_9 shows the four acronym files with their headers and closes again",
  task = "nvim-config/abnahme-runde-nvim-config-im-echten-editor",
  engine = "rpc",
  sizes = { { rows = 40, cols = 110 } },
  requires = {
    {
      lua = [[(vim.env.REPOS_DIR or "") ~= ""
        and vim.uv.fs_stat(vim.env.REPOS_DIR .. "/ui.nvim/lua/ui/slots") ~= nil
        and vim.uv.fs_stat(vim.env.REPOS_DIR .. "/lib.nvim/lua/lib/nvim") ~= nil]],
      reason = "no checkouts of ui.nvim and lib.nvim below $REPOS_DIR",
    },
  },
  files = {
    ["WKDBook-Tricentis/Terminologie/Tosca_Component_Akronyms.md"] = { "AAA  first sheet file" },
    ["WKDBook-Tricentis/Terminologie/Terminologie.md"] = { "BBB  second sheet file" },
    ["WKDBook-Tricentis/MyDomains/Tosca/Cheatsheets/Tosca_Akronyms.md"] = {
      "CCC  third sheet file",
    },
    ["WKDBook-Tricentis/MyDomains/Tosca/Notes/SAP/Akronyms.md"] = { "DDD  fourth sheet file" },
  },
  steps = {
    {
      lua = [[vim.opt.shortmess:append("I")
      vim.g.mapleader = " "
      _G.msgs = {}
      vim.notify = function(m) _G.msgs[#_G.msgs + 1] = tostring(m) end
      local repos = vim.fs.normalize(vim.env.REPOS_DIR)
      for _, name in ipairs({ "lib.nvim", "ui.nvim" }) do vim.opt.rtp:append(repos .. "/" .. name) end
      vim.env.REPOS_DIR = vim.fs.normalize(vim.g.testing_files)
      -- the config hands its options to ui.setup inside a pcall: keep them and stop there
      local ui = require("ui")
      local setup, options = ui.setup, nil
      ui.setup = function(opts) options = opts; error("the sheet has the options", 0) end
      require("config.ui_statusline").setup()
      ui.setup = setup
      assert(options and options.slots, "config.ui_statusline hands no slots to ui.setup")
      ui.setup({ usrcmds = true, slots = options.slots })
      _G.msgs = {}
      -- the text of the float with the acronyms, nil when there is none
      _G.float = function()
        for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          if vim.api.nvim_win_get_config(w).relative ~= "" then
            local buf = vim.api.nvim_win_get_buf(w)
            local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
            if text:find("sheet file", 1, true) then return text end
          end
        end
      end]],
      note = "ui.nvim with the slot table of this config, the acronym files are made up",
    },

    { keys = " _9", note = "<leader>_9: the acronym slot" },
    { wait = "_G.float() ~= nil", note = "a float shows the acronyms" },
    {
      expect = [[(function()
        local text, at = _G.float(), 0
        for _, part in ipairs({
          "<< Terminologie/Tosca_Component_Akronyms.md >>", "AAA  first",
          "<< Terminologie/Terminologie.md >>", "BBB  second",
          "<< MyDomains/Tosca/Cheatsheets/Tosca_Akronyms.md >>", "CCC  third",
          "<< MyDomains/Tosca/Notes/SAP/Akronyms.md >>", "DDD  fourth",
        }) do
          at = text:find(part, at + 1, true) or error("missing or out of order: " .. part, 0)
        end
        return true
      end)()]],
      note = "all four sources, each under its header, in this order",
    },
    { expect = [[not _G.float():find("not found here", 1, true)]], note = "none is missing" },
    { keys = " _9", note = "the same slot again" },
    { wait = "_G.float() == nil", note = "closes the float" },

    { keys = " _9" },
    { wait = "_G.float() ~= nil" },
    { keys = "q", note = "q" },
    { wait = "_G.float() == nil", note = "closes it" },
    { keys = " _9" },
    { wait = "_G.float() ~= nil" },
    { keys = "<Esc>", note = "<Esc>" },
    { wait = "_G.float() == nil", note = "closes it" },

    {
      lua = [[assert(os.remove(vim.g.testing_files .. "/WKDBook-Tricentis/MyDomains/Tosca/Cheatsheets/Tosca_Akronyms.md"))]],
      note = "one of the files is not there (another machine)",
    },
    { keys = " _9" },
    {
      wait = [[(_G.float() or ""):find("(not found here: MyDomains/Tosca/Cheatsheets/Tosca_Akronyms.md)", 1, true) ~= nil]],
      note = "the others are shown, the missing one is named at the end",
    },
    { keys = "q" },
    { expect = "#_G.msgs == 0", note = "no message on the way" },
  },
  judge = {
    "In the real config: the four sources are easy to tell apart in the float, and it is quick to find a term",
  },
  manual = {
    "Once in the own config: <leader>_9 shows the real files, without a line 'not found here'",
  },
}
