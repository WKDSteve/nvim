"""Tests of coverage.py and audit.py on a small made-up config.

    python -m unittest discover TOOLS/scripts/spec-options
"""
import contextlib
import io
import os
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import audit  # noqa: E402
import coverage  # noqa: E402

SPEC = """return {
  {
    "WKDSteve/alpha.nvim",
    dependencies = {
      "WKDSteve/lib.nvim",
    },
    opts = {
      delay_ms = 10,
      -- nested = {
      --   enabled = true,
      -- },
    },
  },
  {
    "someone/foreign.nvim",
    opts = { other = 1 },
  },
  {
    "StefanBartl/beta.nvim",
    opts = {},
  },
}
"""


class Segments(unittest.TestCase):
    def test_own_plugins_under_either_owner_name_and_not_a_foreign_one(self):
        found = coverage.segments(SPEC)
        self.assertEqual(sorted(found), ["alpha", "beta"])

    def test_a_dependency_is_no_plugin_of_its_own(self):
        self.assertNotIn("lib", coverage.segments(SPEC))


class Missing(unittest.TestCase):
    def test_active_and_commented_keys_count_a_missing_one_is_named(self):
        seg = coverage.segments(SPEC)["alpha"]
        rows = ["delay_ms\tnumber\t10", "nested.enabled\tboolean\ttrue", "nested.gone\tboolean\ttrue", "1\tnumber\t1"]
        self.assertEqual(coverage.missing_paths(seg, rows), ["nested.gone"])


class Stale(unittest.TestCase):
    ROWS = ["delay_ms\tnumber\t10", "nested.enabled\tboolean\ttrue", "leafy\ttable\t{}"]

    def test_a_key_no_option_and_no_code_has_is_named_active_or_commented(self):
        seg = (
            '    "WKDSteve/alpha.nvim",\n    opts = {\n      delay_ms = 10,\n      old_one = 1,\n'
            "      -- nested = {\n      --   enabled = true,\n      --   gone_key = false,\n      -- },\n    },\n"
        )
        self.assertEqual(coverage.stale_keys(seg, self.ROWS), ["old_one", "gone_key"])

    def test_lazy_keys_prose_skip_list_source_words_and_a_leaf_table_are_not_stale(self):
        seg = (
            '    "WKDSteve/alpha.nvim",\n    lazy = false,\n    opts = {\n      -- Default: true = on\n'
            "      -- true = on\n      mentioned = 1,\n      listed = 2,\n      leafy = {\n        inside = 1,\n      },\n"
            "    },\n"
        )
        self.assertEqual(
            coverage.stale_keys(seg, self.ROWS, skip=("listed",), source_words=frozenset({"mentioned"})), []
        )

    def test_the_block_line_is_required(self):
        self.assertTrue(coverage.has_block("-- COMMANDS AND KEYMAPS (reference)"))
        self.assertFalse(coverage.has_block("opts = {}"))


class Exempt(unittest.TestCase):
    def test_a_listed_prefix_goes_and_a_new_gap_stays(self):
        kept = audit.without_exempt("testing", ["project", "project.backends", "projects", "other"])
        self.assertEqual(kept, ["projects", "other"])

    def test_a_prefix_with_a_dot_takes_only_what_is_under_it(self):
        kept = audit.without_exempt("recommender", ["custom_aliases", "custom_aliases.math.ceil"])
        self.assertEqual(kept, ["custom_aliases"])

    def test_another_plugin_keeps_the_same_name(self):
        self.assertEqual(audit.without_exempt("ai", ["project.x"]), ["project.x"])


class Audit(unittest.TestCase):
    def test_a_plugin_with_gaps_without_defaults_and_without_a_checkout(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            specs = root / "cfg/lua/plugins/personal/specs"
            specs.mkdir(parents=True)
            (specs / "view.lua").write_text(SPEC, encoding="utf-8")
            (root / "repos/alpha.nvim/docs").mkdir(parents=True)
            (root / "repos/alpha.nvim/README.md").write_text("Use `delay_ms`, not delay_msx.", encoding="utf-8")

            def rows_of(repo, _lib):
                return ["delay_ms\tnumber\t10", "hidden\tboolean\ttrue"] if repo.name == "alpha.nvim" else None

            records = audit.audit(root / "cfg", root / "repos", root / "lib", rows_of)
            by = {r["name"]: r for r in records}
            self.assertEqual(by["alpha"]["spec"], ["hidden"])
            self.assertEqual(by["alpha"]["docs"], ["hidden"], "a longer word does not count for a name")
            self.assertEqual(by["beta"]["state"], "no checkout")
            self.assertNotIn("foreign", by)
            text = audit.table(records)
            self.assertIn("| alpha | view | 2 | 1 | 1 |", text)
            self.assertIn("| beta | view | no checkout | | |", text)

    def test_several_jobs_give_the_same_records_as_one(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            specs = root / "cfg/lua/plugins/personal/specs"
            specs.mkdir(parents=True)
            (specs / "view.lua").write_text(SPEC, encoding="utf-8")
            (specs / "edit.lua").write_text(SPEC.replace("alpha", "gamma").replace("beta", "delta"), encoding="utf-8")
            for name in ("alpha", "beta", "gamma", "delta"):
                (root / f"repos/{name}.nvim").mkdir(parents=True)

            def rows_of(repo, _lib):
                return None if repo.name.startswith("beta") else ["delay_ms\tnumber\t10", "hidden\tboolean\ttrue"]

            one = audit.audit(root / "cfg", root / "repos", root / "lib", rows_of, jobs=1)
            four = audit.audit(root / "cfg", root / "repos", root / "lib", rows_of, jobs=4)
            self.assertEqual(one, four)
            self.assertEqual([r["name"] for r in four], ["alpha", "beta", "delta", "gamma"])
            self.assertEqual(next(r for r in four if r["name"] == "beta")["state"], "no DEFAULTS")


class Main(unittest.TestCase):
    def run_main(self, records, argv):
        real = audit.audit
        audit.audit = lambda *_a, **_k: records
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                return audit.main(["cfg", "repos", *argv])
        finally:
            audit.audit = real

    def test_check_fails_only_on_a_spec_gap(self):
        gap = [{"name": "a", "category": "view", "state": "ok", "options": 1, "spec": ["x"], "docs": []}]
        docs_only = [{"name": "a", "category": "view", "state": "ok", "options": 1, "spec": [], "docs": ["x"]}]
        no_list = [{"name": "a", "category": "view", "state": "no DEFAULTS"}]
        self.assertEqual(self.run_main(gap, []), 0, "without --check a gap is a finding")
        self.assertEqual(self.run_main(gap, ["--check"]), 1)
        self.assertEqual(self.run_main(docs_only, ["--check"]), 0, "a gap in the docs is not the spec's")
        self.assertEqual(self.run_main(no_list, ["--check"]), 0)

    def test_strict_fails_on_a_stale_key_or_a_missing_block_check_does_not(self):
        base = {"name": "a", "category": "view", "state": "ok", "options": 1, "spec": [], "docs": []}
        stale = [{**base, "stale": ["old"]}]
        no_block = [{**base, "no_block": True}]
        for records in (stale, no_block):
            self.assertEqual(self.run_main(records, ["--check"]), 0)
            self.assertEqual(self.run_main(records, ["--strict"]), 1)
        self.assertEqual(self.run_main([base], ["--strict"]), 0)

    def test_check_fails_when_defaults_could_not_be_read(self):
        broken = [{"name": "a", "category": "view", "state": "error", "error": "LOAD_ERROR: module 'x' not found"}]
        self.assertEqual(self.run_main(broken, []), 0, "without --check it is reported, not an exit code")
        self.assertEqual(self.run_main(broken, ["--check"]), 1, "a plugin that drops out must not pass the guard")


class Classify(unittest.TestCase):
    def test_only_a_missing_file_is_no_defaults(self):
        self.assertIsNone(audit.classify("NO_DEFAULTS_FILE\n"))
        for text in ("LOAD_ERROR\tfoo.lua:3: module 'bar' not found\n", "NOT_A_TABLE\tnil\n", "", "\n\n"):
            got = audit.classify(text)
            self.assertIsInstance(got, audit.LoadError, repr(text))
        self.assertIn("module 'bar' not found", audit.classify("LOAD_ERROR\tmodule 'bar' not found"))
        self.assertEqual(audit.classify("a\tnumber\t1\nb\tboolean\ttrue\n"), ["a\tnumber\t1", "b\tboolean\ttrue"])

    def test_audit_keeps_a_load_error_as_its_own_state(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            specs = root / "cfg/lua/plugins/personal/specs"
            specs.mkdir(parents=True)
            (specs / "view.lua").write_text(SPEC, encoding="utf-8")
            (root / "repos/alpha.nvim").mkdir(parents=True)
            records = audit.audit(
                root / "cfg", root / "repos", root / "lib", lambda _r, _l: audit.LoadError("NOT_A_TABLE: nil")
            )
            alpha = next(r for r in records if r["name"] == "alpha")
            self.assertEqual((alpha["state"], alpha["error"]), ("error", "NOT_A_TABLE: nil"))
            self.assertIn("| alpha | view | error | | |", audit.table(records))


def alive(pid):
    if os.name == "nt":
        out = subprocess.run(["tasklist", "/FI", f"PID eq {pid}", "/NH"], capture_output=True).stdout or b""
        return str(pid).encode() in out.split()
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    return True


class ChildTimeout(unittest.TestCase):
    def test_a_hanging_child_is_stopped_with_what_it_started(self):
        with tempfile.TemporaryDirectory() as tmp:
            pidfile = Path(tmp) / "grandchild.pid"
            # The child starts a grandchild that sleeps, writes its PID and then sleeps itself.
            script = (
                "import subprocess, sys, time\n"
                "g = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(60)'])\n"
                f"open({str(pidfile)!r}, 'w').write(str(g.pid))\n"
                "time.sleep(60)\n"
            )
            real_cmd, real_timeout = audit.child_cmd, audit.CHILD_TIMEOUT_S
            audit.child_cmd = lambda _r, _l: [sys.executable, "-c", script]
            audit.CHILD_TIMEOUT_S = 3
            try:
                started = time.monotonic()
                got = audit.default_rows(Path(tmp), Path(tmp))
                took = time.monotonic() - started
            finally:
                audit.child_cmd, audit.CHILD_TIMEOUT_S = real_cmd, real_timeout
            self.assertIsInstance(got, audit.LoadError)
            self.assertIn("did not finish within 3 s", got)
            self.assertLess(took, 30, "it does not wait for the child's own end")
            grandchild = int(pidfile.read_text())
            for _ in range(20):
                if not alive(grandchild):
                    break
                time.sleep(0.25)
            self.assertFalse(alive(grandchild), "the grandchild went with the child")

    def test_a_child_that_cannot_start_is_an_error(self):
        real = audit.child_cmd
        audit.child_cmd = lambda _r, _l: ["this-program-does-not-exist-k16"]
        try:
            got = audit.default_rows(Path("."), Path("."))
        finally:
            audit.child_cmd = real
        self.assertIsInstance(got, audit.LoadError)
        self.assertIn("could not start", got)

    def test_nothing_starts_after_the_deadline(self):
        got = audit.default_rows(Path("."), Path("."), deadline=time.monotonic() - 1)
        self.assertIsInstance(got, audit.LoadError)
        self.assertIn("deadline", got)


if __name__ == "__main__":
    unittest.main()
