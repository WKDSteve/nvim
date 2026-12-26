"""Tests of reference.py (value lists, commands and keymaps) and of audit.py's `--strict`.

    python -m unittest discover TOOLS/scripts/spec-options
"""
import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import audit  # noqa: E402
import reference  # noqa: E402

TYPES = '''---@alias Alpha.Mode "float"|"split" | "vsplit"
---@alias Alpha.Side
---| "left"   # the left edge
---| '"right"' # the right edge
--- prose inside the alias block
---| "top"

---@class Alpha.Config
---@field mode? Alpha.Mode How it opens
---@field side Alpha.Side|nil
---@field style "plain"|"fancy" # a literal union right in the field
---@field width integer|"auto" Columns, or "auto"
---@field count integer

---@class Alpha.Popup
---@field style "rounded"|"single"

---@class Alpha.Other
---@field align "left"|"right"
---@class Alpha.Other2
---@field align "top"|"bottom"
'''


def write(root, rel, text):
    path = Path(root) / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    return path


class Union(unittest.TestCase):
    def test_members_and_the_description_after_them(self):
        self.assertEqual(reference.split_union('"a"|"b" | My.Alias? the rest | is prose'), ['"a"', '"b"', "My.Alias?"])
        self.assertEqual(reference.split_union("fun(x: string): boolean|nil"), ["fun(x: string): boolean", "nil"])
        self.assertEqual(reference.split_union("table<string, integer>|false"), ["table<string, integer>", "false"])

    def test_literals_in_every_quoting(self):
        self.assertEqual([reference.literal(m) for m in ('"a"', "'b'", "'\"c\"'", "d", '"e"?')], ["a", "b", "c", None, "e"])


class Values(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        write(self.tmp.name, "lua/alpha/@types/init.lua", TYPES)
        self.aliases, self.fields = reference.types_for(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_inline_and_block_aliases_and_literal_fields(self):
        rows = ["mode\tstring\t\"float\"", "win.side\tstring\t\"left\"", "count\tnumber\t1", "width\tstring\t\"auto\""]
        found, ambiguous = reference.value_lists(rows, self.aliases, self.fields)
        self.assertEqual(found["mode"], ["float", "split", "vsplit"])
        self.assertEqual(found["win.side"], ["left", "right", "top"], "prose lines in the alias block are no members")
        self.assertEqual(found["width"], ["auto"], "the literals of a mixed union")
        self.assertNotIn("count", found)
        self.assertEqual(ambiguous, [])

    def test_fields_that_disagree_need_the_parent_in_the_class_name(self):
        rows = ["popup.style\tstring\t\"rounded\"", "align\tstring\t\"left\"", "table\ttable"]
        found, ambiguous = reference.value_lists(rows, self.aliases, self.fields)
        self.assertEqual(found["popup.style"], ["rounded", "single"])
        self.assertEqual(ambiguous, ["align"], "two classes, no parent to choose by: left out, but named")

    def test_a_quote_character_is_one_literal_each(self):
        self.assertEqual(reference.values_of("""'"'|"'" # the quote""", {}), ['"', "'"])

    def test_a_string_default_outside_the_list_is_another_field(self):
        with tempfile.TemporaryDirectory() as tmp:
            write(tmp, "lua/t/dash.lua", '---@class T.Dash\n---@field view? "list"|"stages"\n')
            aliases, fields = reference.types_for(tmp)
            found, _ = reference.value_lists(['keys.dash.view\tstring\t"v"', 'dash.view\tstring\t"list"'], aliases, fields)
            self.assertEqual(found, {"dash.view": ["list", "stages"]}, "a key `v` takes no view modes")

    def test_a_same_named_field_without_literals_takes_part(self):
        with tempfile.TemporaryDirectory() as tmp:
            write(
                tmp,
                "lua/t/types.lua",
                '---@class T.Keys.Dashboard\n---@field status string\n'
                '---@class T.Report\n---@field status "pass"|"fail"\n'
                '---@class T.Config\n---@field level "a"|"b"\n---@class T.Other\n---@field level integer\n',
            )
            aliases, fields = reference.types_for(tmp)
            found, ambiguous = reference.value_lists(
                ["keys.dashboard.status\tstring\tnil", "report.status\tstring\tnil", "level\tstring\tnil"], aliases, fields
            )
            self.assertNotIn("keys.dashboard.status", found, "the class with the most path segments wins")
            self.assertEqual(found["report.status"], ["pass", "fail"])
            self.assertEqual(ambiguous, ["level"], "no parent to choose by between a list and an integer")

    def test_lib_aliases_resolve_a_plugin_field(self):
        with tempfile.TemporaryDirectory() as lib:
            write(lib, "lua/lib/types.lua", '---@alias Lib.Pos "top"|"bottom"\n')
            write(self.tmp.name, "lua/alpha/more.lua", "---@class Alpha.Bar\n---@field pos Lib.Pos\n")
            aliases, fields = reference.types_for(self.tmp.name, lib)
            found, _ = reference.value_lists(["bar.pos\tstring\t\"top\""], aliases, fields)
            self.assertEqual(found["bar.pos"], ["top", "bottom"])


SEG = '''    opts = {
      -- How the window opens.
      -- "float" | "split" | "vsplit"
      -- mode = "float",
      -- Which edge.
      -- side = "left", -- "left" | "right"
      -- "rounded" = soft corners
      -- true = on
      -- other = 1,
      -- style = "single",
      cmd = { "AlphaOpen" },
      -- :AlphaClose closes it; <leader>aa opens it
    },
'''


class MissingValues(unittest.TestCase):
    def test_the_block_above_the_key_and_the_key_line_count(self):
        got = reference.missing_values(
            SEG,
            {
                "mode": ["float", "split", "vsplit"],
                "side": ["left", "right", "top"],
                "style": ["rounded", "single"],
                "gone": ["x"],
            },
        )
        self.assertNotIn("mode", got)
        self.assertEqual(got["side"], ["top"])
        self.assertEqual(got["style"], ["rounded"], "another option's line ends the block above")
        self.assertNotIn("gone", got, "a missing option is coverage.py's finding, not a value gap")

    def test_prose_about_values_does_not_end_the_block(self):
        seg = '      -- "lazy" = loads on access\n      -- true = on\n      -- strategy = "eager",\n'
        self.assertEqual(reference.missing_values(seg, {"strategy": ["lazy", "eager"]}), {})


BINDINGS = """# Bindings

## User commands

| Command | Does |
| --- | --- |
| `:AlphaOpen [x]` | open |
| `:AlphaClose` | close |

Also `:AlphaToggle` flips it, and `:Lazy` is lazy.nvim's.

### `:AlphaDebug`

## Migration from the old command names

| Old | New |
| --- | --- |
| `:AlphaOld` | `:Alpha open` |

## Keymaps

| Key | Mode | Does |
| --- | --- | --- |
| `<leader>aa` | n | open |
| `<leader>ab`, `<leader>ac` | n | the first one counts |
| `:w` | n | a command the buffer answers |

| Action | Default | Does |
| --- | --- | --- |
| `toggle` | `<A-h>` | toggle |
| `clear` | off | not bound |

### Buffer-local — the list window

| Key | Does |
| --- | --- |
| `q` | close |

## Window keys

Every key below is buffer-local to the float.

| Key | Does |
| --- | --- |
| `<CR>` | pick |

## Other

| key | buffer | desc |
| --- | --- | --- |
| `x` | history | close |
"""


class Bindings(unittest.TestCase):
    def test_commands_and_global_keymaps(self):
        with tempfile.TemporaryDirectory() as tmp:
            write(tmp, "docs/BINDINGS.md", BINDINGS)
            write(tmp, "lua/alpha/init.lua", 'vim.api.nvim_create_user_command("AlphaToggle", f, {})\n')
            commands, keymaps = reference.bindings(tmp)
            self.assertEqual(commands, ["AlphaOpen", "AlphaClose", "AlphaDebug", "AlphaToggle"])
            self.assertEqual(keymaps, ["<leader>aa", "<leader>ab", "<A-h>"])

    def test_the_key_column_wherever_it_stands(self):
        text = (
            "# B\n\n## Keymaps\n\n| Mode | Default lhs | Config key |\n| --- | --- | --- |\n| n | `<leader>ss` | `panel` |\n\n"
            "## More\n\n| Default Key (`default`) | Config Key (`config`) |\n| --- | --- |\n| `<leader>dp` | `\"dir\"` |\n\n"
            "## Actions\n\n| Action | Default | Does |\n| --- | --- | --- |\n| `toggle` | `<A-h>` | t |\n"
        )
        with tempfile.TemporaryDirectory() as tmp:
            write(tmp, "docs/BINDINGS.md", text)
            self.assertEqual(reference.bindings(tmp)[1], ["<leader>ss", "<leader>dp", "<A-h>"])

    def test_keys_inside_a_popup_are_local(self):
        text = "# B\n\n## Keymaps - inside the TableView popup\n\n| Key | Alt | Does |\n| --- | --- | --- |\n| `<M-Right>` | `<M-l>` | w |\n"
        with tempfile.TemporaryDirectory() as tmp:
            write(tmp, "docs/BINDINGS.md", text)
            self.assertEqual(reference.bindings(tmp)[1], [])

    def test_no_file_is_none(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertIsNone(reference.bindings(tmp))

    def test_missing_bindings(self):
        cmds, keys = reference.missing_bindings(SEG, (["AlphaOpen", "AlphaClose", "AlphaGone"], ["<leader>aa", "<A-h>"]))
        self.assertEqual((cmds, keys), (["AlphaGone"], ["<A-h>"]))


class Strict(unittest.TestCase):
    def run_main(self, records, argv):
        real = audit.audit
        audit.audit = lambda *_a, **_k: records
        try:
            with contextlib.redirect_stdout(io.StringIO()) as out:
                return audit.main(["cfg", "repos", *argv]), out.getvalue()
        finally:
            audit.audit = real

    def record(self, category, **gaps):
        return {"name": "a", "category": category, "state": "ok", "options": 1, "spec": [], "docs": [], **gaps}

    def test_check_ignores_reference_gaps_strict_does_not(self):
        rec = [self.record("view", keymaps=["<leader>x"])]
        self.assertEqual(self.run_main(rec, ["--check"])[0], 0, "the drift guard keeps its meaning")
        self.assertEqual(self.run_main(rec, ["--strict"])[0], 1)
        self.assertEqual(self.run_main([self.record("view", values={"m": ["x"]})], ["--strict"])[0], 1)
        self.assertEqual(self.run_main([self.record("view", commands=["A"])], ["--strict"])[0], 1)
        self.assertEqual(self.run_main([self.record("view")], ["--strict"])[0], 0)

    def test_only_limits_strict_to_the_named_categories(self):
        rec = [self.record("view", keymaps=["<leader>x"])]
        self.assertEqual(self.run_main(rec, ["--strict", "--only", "edit,foundation"])[0], 0)
        self.assertEqual(self.run_main(rec, ["--strict", "--only", "foundation,view"])[0], 1)
        spec_gap = [{**self.record("view"), "spec": ["y"]}]
        self.assertEqual(self.run_main(spec_gap, ["--strict", "--only", "edit"])[0], 1, "an option gap fails anywhere")

    def test_wrong_arguments_are_a_usage_error_not_a_pass(self):
        rec = [self.record("view")]
        self.assertEqual(audit.main(["--strict", "--only", "navigate"]), 2, "flags where the paths belong")
        self.assertEqual(self.run_main(rec, ["--strict", "--only", "navigat"])[0], 2, "an unknown category")
        self.assertEqual(self.run_main([], ["--check"])[0], 2, "no spec file under the root")

    def test_the_lines_the_drift_guard_does_not_read(self):
        rec = [self.record("view", values={"m": ["x", "y"]}, commands=["A"], keymaps=["<k>"])]
        out = self.run_main(rec, [])[1]
        self.assertIn('Werte: `m` ohne "x", "y"', out)
        self.assertIn("Befehle: `:A`", out)
        self.assertIn("Keymaps: `<k>`", out)
        self.assertNotIn("\nSpec:", out)

    def test_values_skip_drops_a_listed_option(self):
        with tempfile.TemporaryDirectory() as tmp:
            write(tmp, "lua/alpha/types.lua", '---@class A.Table\n---@field border "single"|"rounded"\n')
            real = dict(audit.VALUES_SKIP)
            audit.VALUES_SKIP["alpha"] = ("hover.border",)
            try:
                rows = ['hover.border\tstring\t"rounded"', 'table.border\tstring\t"single"']
                gaps = audit.reference_gaps("alpha", "-- border = 1,\n", rows, Path(tmp), None)
            finally:
                audit.VALUES_SKIP.clear()
                audit.VALUES_SKIP.update(real)
            self.assertEqual(gaps["values"], {"table.border": ["single", "rounded"]})

    def test_bindings_skip_drops_a_listed_name(self):
        with tempfile.TemporaryDirectory() as tmp:
            write(tmp, "docs/BINDINGS.md", BINDINGS)
            real = dict(audit.BINDINGS_SKIP)
            audit.BINDINGS_SKIP["alpha"] = ("<leader>aa", "AlphaDebug")
            try:
                gaps = audit.reference_gaps("alpha", "", [], Path(tmp), None)
            finally:
                audit.BINDINGS_SKIP.clear()
                audit.BINDINGS_SKIP.update(real)
            self.assertEqual(gaps["commands"], ["AlphaOpen", "AlphaClose"])
            self.assertEqual(gaps["keymaps"], ["<leader>ab", "<A-h>"])


if __name__ == "__main__":
    unittest.main()
