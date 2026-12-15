-- Feature sheet: `:Cdx rules <bundle>` reads the rules of a bundle of docs/NOTES/CDX/templates/RULES from the real
-- rules-vault ($RULES_VAULT, through origin/main after a `git fetch`) and copies them to the system clipboard
-- (lua/bindings/usrcmds/cdx/init.lua, rules.lua), typed in the installed config. The copy goes through the config's
-- own clipboard provider, whose program is a recording stand-in (fixtures/stand_ins.lua), and the + register reads
-- back what was copied (fixtures/clipboard_memory.lua): the real clipboard is neither written nor read. Needs
-- $RULES_VAULT in the editor's environment. On CI and without an installed config: a skip.
return {
  id = "nvim-config.cdx-rules",
  feature = "nvim-config.cdx-rules",
  title = "nvim-config: :Cdx rules copies the rules of a bundle from the rules-vault, --full with reason and evidence",
  task = "nvim-config/cdx-rules-buendel-und-cdx-open-rules-buendel-regel-buendel",
  config = "user",
  fakes = { "win32yank", "wl-copy", "xclip", "xsel", "pbcopy" },
  sizes = { { rows = 24, cols = 110 } },
  steps = {
    { wait = "package.loaded['lazy'] ~= nil", timeout = 10000, note = "the config is up" },
    { wait = "vim.fn.exists(':Cdx') == 2", timeout = 30000, note = ":Cdx is there" },
    {
      expect = "(vim.env.RULES_VAULT or '') ~= '' and vim.fn.isdirectory(vim.env.RULES_VAULT) == 1",
      note = "$RULES_VAULT names the rules-vault",
    },
    {
      lua = [[
        vim.opt.shortmess:append("I")
        _G.H = dofile(vim.fn.getcwd() .. "/TESTS/sheets/fixtures/helpers.lua")
        H.runtime("stand_ins", vim.env.TESTING_FAKES, { "win32yank", "wl-copy", "xclip", "xsel", "pbcopy" })
        _G.COPIED = H.runtime("clipboard_memory")
        _G.TOOL = vim.fn.has("win32") == 1 and "win32yank" or "wl-copy"
      ]],
      note = "the clipboard tool is a stand-in, the + register remembers the copy",
    },
    { keys = ":Cdx rules newChat<CR>" },
    { wait = "#H.calls(TOOL) >= 1", timeout = 30000, note = "the clipboard tool was started once" },
    {
      expect = [[(function()
        local text = table.concat(COPIED("+") or {}, "\n")
        return text:find("# Regeln: newChat", 1, true) ~= nil
          and text:find("- `ALLG-01` **", 1, true) ~= nil
          and text:find("Begründung:", 1, true) == nil
      end)()]],
      note = "the + register holds the brief form of the bundle, without reasons",
    },
    { wait = "H.heard('Copied newChat.md')", timeout = 15000, note = "it says what it copied" },
    { keys = ":Cdx rules childChat --full<CR>" },
    { wait = "#H.calls(TOOL) >= 2", timeout = 30000, note = "copied a second time" },
    {
      expect = [[(function()
        local text = table.concat(COPIED("+") or {}, "\n")
        return text:find("# Regeln: childChat", 1, true) ~= nil and text:find("Begründung:", 1, true) ~= nil
      end)()]],
      note = "--full copies the full text with the reasons",
    },
    { expect = "H.no_errors()", note = "no error message on the way" },
  },
  judge = {
    "The message after each copy names the bundle and the number of rules copied",
  },
  manual = {
    "Once in a real session: :Cdx rules childChat and paste into a brief; the rules read like kontext/*.md",
  },
}
