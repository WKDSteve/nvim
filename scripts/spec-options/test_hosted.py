"""Tests of what the hosted daily run needs: nil defaults, paste lines and the commit that brought an option, omitted
and unfetched plugins, private exceptions, fetch.py and the workflow itself.

    python -m unittest discover scripts/spec-options
"""
import contextlib
import io
import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import audit  # noqa: E402
import fetch  # noqa: E402
import options  # noqa: E402

WORKFLOW = Path(__file__).parents[2] / ".github/workflows/spec-options.yml"

SPEC = """return {
  {
    "WKDSteve/alpha.nvim",
    -- COMMANDS AND KEYMAPS
    opts = {
      delay_ms = 10,
    },
  },
  {
    "WKDSteve/secret.nvim",
    opts = {},
  },
}
"""

DEFAULTS = """---@type Alpha.Config
return {
  delay_ms = 10,
  -- cache_dir = nil, -- where
  popup = {
    border = "none",
  },
}
"""

TYPES = """---@class Alpha.Config
---@field delay_ms? integer Wait
---@field log_file? string Where to log
---@field popup? Alpha.Popup
---@field _private? boolean
---@field name string

---@class Alpha.Popup
---@field border? "none"|"single"
---@field title? string The title line
"""

ROWS = ["delay_ms\tnumber\t10", "popup\ttable", 'popup.border\tstring\t"none"']


def git(repo, *args):
    base = ["git", "-C", str(repo), "-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false",
            "-c", "core.hooksPath=", "-c", "init.defaultBranch=main"]
    return subprocess.run([*base, *args], check=True, capture_output=True, text=True).stdout.strip()


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def plugin(root):
    repo = Path(root) / "repos/alpha.nvim"
    write(repo / "lua/alpha/config/DEFAULTS.lua", DEFAULTS)
    write(repo / "lua/alpha/@types/init.lua", TYPES)
    git(repo, "init", "-q")
    git(repo, "add", "-A")
    git(repo, "commit", "-qm", "base")
    write(Path(root) / "cfg/lua/plugins/personal/specs/view.lua", SPEC)
    return repo


class NilDefaults(unittest.TestCase):
    def test_from_a_commented_line_and_from_the_config_class(self):
        with tempfile.TemporaryDirectory() as tmp:
            rows = options.nil_rows(plugin(tmp), ROWS)
        self.assertEqual([r.split("\t")[0] for r in rows], ["cache_dir", "log_file", "popup.title"])

    def test_the_audit_reports_them_with_a_line_to_paste_and_the_commit(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = plugin(tmp)
            sha = git(repo, "log", "--format=%h", "-1")
            records = audit.audit(Path(tmp) / "cfg", Path(tmp) / "repos", Path(tmp) / "lib",
                                  lambda _r, _l: ROWS, omit=("secret",))
        alpha = next(r for r in records if r["name"] == "alpha")
        self.assertIn("log_file", alpha["spec"])
        self.assertIn("popup.title", alpha["spec"])
        lines = "\n".join(alpha["lines"])
        self.assertIn(f"log_file: -- log_file = nil, -- string  Where to log  [{sha}]", lines)
        self.assertIn('popup.border: -- border = "none", -- "none" | "single"', lines)


class Hosted(unittest.TestCase):
    def run_main(self, argv):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = audit.main(argv)
        return code, out.getvalue()

    def test_an_omitted_plugin_is_named_and_an_unfetched_one_fails_the_run(self):
        real = audit.default_rows
        with tempfile.TemporaryDirectory() as tmp:
            write(Path(tmp) / "cfg/lua/plugins/personal/specs/view.lua", SPEC)
            (Path(tmp) / "repos").mkdir()
            args = [str(Path(tmp) / "cfg"), str(Path(tmp) / "repos"), "--omit", "secret"]
            code, text = self.run_main([*args, "--require-checkouts"])
            self.assertEqual(code, 1)
            self.assertIn("Ausgelassen (nicht gelesen, prüft der lokale Lauf): secret", text)
            self.assertIn("Ohne Checkout (nicht geprüft): alpha", text)
            self.assertEqual(self.run_main([*args, "--check"])[0], 0, "without the flag a missing checkout passes")
        self.assertIs(audit.default_rows, real)

    def test_private_exceptions_come_from_a_file(self):
        before = dict(audit.STALE_SKIP)
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "skips.json"
            path.write_text(json.dumps({"STALE_SKIP": {"secret": ["one"]}}), encoding="utf-8")
            try:
                audit.load_private_skips(path)
                self.assertEqual(audit.STALE_SKIP["secret"], ("one",))
            finally:
                audit.STALE_SKIP.clear()
                audit.STALE_SKIP.update(before)

    def test_no_private_plugin_has_exceptions_in_this_public_tool(self):
        for table_ in (audit.NOT_IN_SPEC, audit.VALUES_SKIP, audit.BINDINGS_SKIP, audit.STALE_SKIP):
            self.assertFalse({"casedesk", "my"} & set(table_))


class Fetch(unittest.TestCase):
    def test_every_plugin_and_lib_is_cloned_and_a_failure_is_red(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write(root / "cfg/lua/plugins/personal/specs/view.lua", SPEC)
            for name in ("alpha", "lib"):
                repo = root / f"origin/{name}.nvim"
                repo.mkdir(parents=True)
                git(repo, "init", "-q")
                git(repo, "commit", "-qm", "base", "--allow-empty")
            (root / "out").mkdir()
            args = [str(root / "cfg"), str(root / "out"), "--base", str(root / "origin")]
            with contextlib.redirect_stdout(io.StringIO()) as out:
                self.assertEqual(fetch.main([*args, "--omit", "secret"]), 0)
            self.assertIn("fetched 2 of 2, omitted: secret", out.getvalue())
            self.assertTrue((root / "out/alpha.nvim/.git").is_dir())
            (root / "out2").mkdir()
            args[1] = str(root / "out2")
            with contextlib.redirect_stdout(io.StringIO()) as out:
                self.assertEqual(fetch.main(args), 1, "secret.nvim cannot be cloned")
            self.assertIn("secret: not fetched", out.getvalue())


class Workflow(unittest.TestCase):
    def test_daily_read_only_without_secrets_and_with_pinned_actions(self):
        text = WORKFLOW.read_text(encoding="utf-8")
        self.assertRegex(text, r"schedule:\s*\n\s*- cron:")
        self.assertRegex(text, r"(?m)^permissions:\n  contents: read\n")
        self.assertEqual(text.count("permissions:"), 1)
        self.assertNotIn("secrets.", text)
        self.assertNotIn("pull_request", text)
        uses = re.findall(r"uses:\s*(\S+)", text)
        self.assertTrue(uses)
        for ref in uses:
            self.assertRegex(ref, r"@[0-9a-f]{40}$")

    def test_omits_the_private_plugins_and_requires_every_other_checkout(self):
        text = WORKFLOW.read_text(encoding="utf-8")
        self.assertEqual(text.count("--omit casedesk,my"), 2, "fetch and audit")
        self.assertIn("--require-checkouts", text)
        self.assertIn("--strict", text)


if __name__ == "__main__":
    unittest.main()
