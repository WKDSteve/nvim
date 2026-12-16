-- Live check: the own sessions attach of the config (lua/bindings/mappings/sessions.lua, run at UIReady). `<leader>hm`,
-- `<C-e>`, `<M-S>` and `<M-1>` each carry a session description ("Session: ..." from the plugin, "[Session] ..." from the config), and the which-key popup on `<leader>h` shows the
-- group "Session". Hand checklist: ALL/manual-test-checklists/sessions.md, section 12. On CI and without an installed
-- config the sheet is a skip (`config = "user"`).
return {
  id = "nvim-config.sessions-keys",
  title = "nvim-config: the session keys carry a session description and which-key shows the group on <leader>h",
  task = "nvim-config/blaetter-mit-echter-config-diff-nvim-befehle-vor-dem-ersten",
  config = "user",
  sizes = { { rows = 30, cols = 120 } },
  steps = {
    { wait = "package.loaded['lazy'] ~= nil", timeout = 15000, note = "the config is up" },
    {
      wait = "vim.fn.maparg('<C-e>', 'n', false, true).desc ~= nil",
      timeout = 30000,
      note = "the attach ran (it waits for UIReady)",
    },
    {
      lua = [[
        _G.DESC = function(lhs)
          return vim.fn.maparg(lhs, "n", false, true).desc or ""
        end
      ]],
    },
    {
      expect = "DESC('<leader>hm'):find('Session', 1, true) ~= nil",
      note = "<leader>hm has a session description",
    },
    {
      expect = "DESC('<C-e>'):find('Session', 1, true) ~= nil",
      note = "<C-e> has a session description",
    },
    {
      expect = "DESC('<M-S>'):find('Session', 1, true) ~= nil",
      note = "<M-S> has a session description",
    },
    {
      expect = "DESC('<M-1>'):find('Session', 1, true) ~= nil",
      note = "<M-1> has a session description",
    },
    {
      lua = [[
        -- which-key holds the group labels back until lazy announces it loaded; load it, then show the popup.
        pcall(function()
          require("lazy").load({ plugins = { "which-key.nvim" } })
        end)
        vim.api.nvim_exec_autocmds("User", { pattern = "LazyLoad", data = "which-key.nvim" })
        _G.wk_text = function()
          local out = {}
          for _, win in ipairs(vim.api.nvim_list_wins()) do
            local buf = vim.api.nvim_win_get_buf(win)
            if vim.bo[buf].filetype == "wk" then
              vim.list_extend(out, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
            end
          end
          return table.concat(out, " | ")
        end
        -- a <Space> sent over RPC opens no popup in the child; its own show() builds the same view, and called
        -- directly it would block the RPC call
        vim.schedule(function()
          require("which-key").show({ keys = "<leader>h" })
        end)
      ]],
      note = "the which-key popup for <leader>h",
    },
    {
      wait = "_G.wk_text():find('Session', 1, true) ~= nil",
      timeout = 15000,
      note = "the popup names the group Session",
    },
    { input = "<Esc>" },
  },
}
