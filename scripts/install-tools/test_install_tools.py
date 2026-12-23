"""Tests for install_tools.py: python -I scripts/install-tools/test_install_tools.py"""

import json
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import install_tools as it  # noqa: E402


def make_repos(specs):
    root = tempfile.mkdtemp(prefix="install-tools-test-")
    for plugin, tools in specs.items():
        d = os.path.join(root, plugin, "docs")
        os.makedirs(d)
        with open(os.path.join(d, "install.json"), "w", encoding="utf-8") as f:
            json.dump({"tools": tools}, f)
    return root


class MergeTest(unittest.TestCase):
    def test_one_entry_per_bin_with_all_declarers(self):
        root = make_repos({
            "a.nvim": [{"bin": "rg", "why": "first", "pkg": {"winget": "A.Rg"}}],
            "b.nvim": [{"bin": "rg", "required": True, "why": "second", "pkg": {"winget": "B.Rg", "apt": "ripgrep"}}],
        })
        try:
            tools, _, problems = it.collect(root)
        finally:
            shutil.rmtree(root)
        rg = tools["rg"]
        self.assertTrue(rg["required"])
        self.assertEqual(rg["why"], "first")
        self.assertEqual(rg["pkg"]["apt"], "ripgrep")
        self.assertEqual(rg["used_by"][:2], ["a.nvim", "b.nvim"])
        self.assertEqual(problems, [])

    def test_override_wins_over_spec_package(self):
        root = make_repos({"x.nvim": [{"bin": "node", "why": "w", "pkg": {"winget": "OpenJS.NodeJS"}}]})
        try:
            tools, _, _ = it.collect(root)
        finally:
            shutil.rmtree(root)
        self.assertEqual(tools["node"]["pkg"]["winget"], "OpenJS.NodeJS.LTS")
        self.assertEqual(tools["node"]["group"], "core")

    def test_string_alternatives_do_not_become_characters(self):
        dst = {"bin": "gs"}
        it.merge_tool(dst, {"bin": "gs", "bin_alternatives": "gswin64c", "paths": {"win": "C:\\x"}}, "p")
        self.assertEqual(dst["bin_alternatives"], [])
        self.assertEqual(dst["paths"]["win"], [])
        self.assertIsNone(it.find_tool({"bin": "definitely-not-a-tool-xyz", "bin_alternatives": "abc"}))

    def test_missing_specs_are_reported(self):
        root = tempfile.mkdtemp(prefix="install-tools-empty-")
        try:
            _, _, problems = it.collect(root)
        finally:
            shutil.rmtree(root)
        self.assertTrue(any("REPOS_DIR" in p for p in problems))


class PlaceholderTest(unittest.TestCase):
    """A version manager's pnpm that is on the PATH and only says that it is not installed."""

    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="install-tools-probe-")
        self.path = os.environ["PATH"]
        os.environ["PATH"] = self.dir
        it._PROBED.clear()

    def tearDown(self):
        os.environ["PATH"] = self.path
        it._PROBED.clear()
        shutil.rmtree(self.dir)

    def fake(self, code):
        name = os.path.join(self.dir, "fakepm" + (".cmd" if os.name == "nt" else ""))
        with open(name, "w", encoding="utf-8") as f:
            f.write("@exit /b %d\n" % code if os.name == "nt" else "#!/bin/sh\nexit %d\n" % code)
        os.chmod(name, 0o755)

    TOOL = {"bin": "fakepm", "probe": ["--version"], "pkg": {"winget": "x.y"}, "alt": {"npm": "fakepm"}}

    def test_a_program_that_does_not_answer_is_missing_and_npm_installs_it(self):
        self.fake(1)
        self.assertIsNone(it.find_tool(self.TOOL))
        self.assertEqual(it.route_for(self.TOOL, ["winget"]), ("npm", "fakepm"))

    def test_one_that_answers_is_there(self):
        self.fake(0)
        self.assertIsNotNone(it.find_tool(self.TOOL))
        self.assertEqual(it.route_for(self.TOOL, ["winget"]), ("winget", "x.y"))

    def test_nothing_on_the_path_takes_the_package_manager(self):
        self.assertIsNone(it.find_tool(self.TOOL))
        self.assertEqual(it.route_for(self.TOOL, ["winget"]), ("winget", "x.y"))

    def test_the_manifest_probes_pnpm(self):
        # through collect(): the merge takes only the fields it knows, and lost this one
        root = make_repos({"x.nvim": [{"bin": "rg", "why": "w"}]})
        try:
            tools, _, _ = it.collect(root)
        finally:
            shutil.rmtree(root)
        self.assertEqual(tools["pnpm"]["probe"], ["--version"])


class RouteTest(unittest.TestCase):
    def test_package_manager_before_alt_before_url(self):
        t = {"pkg": {"scoop": "s"}, "alt": {"pip": "p", "url": "u"}}
        self.assertEqual(it.route_for(t, ["winget", "scoop"]), ("scoop", "s"))
        self.assertEqual(it.route_for(t, ["winget"]), ("pip", "p"))
        self.assertEqual(it.route_for({"alt": {"url": "u"}}, ["apt"]), ("url", "u"))
        self.assertEqual(it.route_for({}, ["apt"]), ("none", ""))

    def test_winget_one_call_per_package_deduplicated(self):
        cmds = it.commands_for("winget", ["Gyan.FFmpeg", "Gyan.FFmpeg", "qpdf.qpdf"], yes=False)
        self.assertEqual(len(cmds), 2)
        self.assertNotIn("--accept-package-agreements", cmds[0])


class InstallKindTest(unittest.TestCase):
    def setUp(self):
        self._sudo = it.needs_sudo
        it.needs_sudo = lambda: False

    def tearDown(self):
        it.needs_sudo = self._sudo

    def test_one_unknown_package_does_not_block_the_others(self):
        calls = []

        def runner(argv):
            calls.append(argv)
            if argv[:2] == ["apt-get", "update"]:
                return 0
            return 100 if "lazygit" in argv else 0

        items = [({"bin": "lazygit"}, "lazygit"), ({"bin": "jq"}, "jq"), ({"bin": "zip"}, "zip")]
        failed = it.install_kind("apt", items, True, runner)
        self.assertEqual(failed, ["lazygit"])
        self.assertEqual(calls[0], ["apt-get", "update"])
        self.assertIn(["apt-get", "install", "-y", "jq"], calls)

    def test_npm_failure_is_not_retried(self):
        items = [({"bin": "cspell"}, "cspell")]
        failed = it.install_kind("npm", items, True, lambda argv: 1)
        self.assertEqual(failed, ["cspell"])

    def test_winget_already_installed_is_no_failure(self):
        # winget answers "no newer version" (0x8A15002B) and "already installed" (0x8A150061) with a
        # non-zero exit code; a negative (signed) code counts the same
        items = [({"bin": "fd"}, "sharkdp.fd"), ({"bin": "rg"}, "BurntSushi.ripgrep.MSVC")]
        codes = {"sharkdp.fd": 0x8A15002B, "BurntSushi.ripgrep.MSVC": 0x8A150061 - (1 << 32)}
        failed = it.install_kind("winget", items, True, lambda argv: codes[argv[argv.index("--id") + 1]])
        self.assertEqual(failed, [])

    def test_winget_other_exit_codes_still_fail(self):
        items = [({"bin": "fd"}, "sharkdp.fd")]
        failed = it.install_kind("winget", items, True, lambda argv: 0x8A15005E)
        self.assertEqual(failed, ["fd"])


class UnattendedTest(unittest.TestCase):
    """One confirmation before the start is enough for the Linux package managers."""

    def setUp(self):
        self._saved = (it.needs_sudo, it.ask, it.run, it.find_tool, it.OS, it.WSL)
        it.needs_sudo = lambda: False
        it.find_tool = lambda t: None
        it.OS, it.WSL = "linux", False
        self.calls = []
        it.run = lambda argv, dry: self.calls.append(argv) or 0

    def tearDown(self):
        it.needs_sudo, it.ask, it.run, it.find_tool, it.OS, it.WSL = self._saved

    def test_apt_does_not_ask_again_after_the_confirmation(self):
        it.ask = lambda question, yes: True
        rows = [{"bin": "jq", "pkg": {"apt": "jq"}}, {"bin": "zip", "pkg": {"apt": "zip"}}]
        it.install(rows, ["apt"], False, False)
        self.assertIn(["apt-get", "install", "-y", "jq", "zip"], self.calls)

    def test_nothing_runs_without_the_confirmation(self):
        it.ask = lambda question, yes: False
        self.assertEqual(it.install([{"bin": "jq", "pkg": {"apt": "jq"}}], ["apt"], False, False), 2)
        self.assertEqual(self.calls, [])

    def test_winget_licences_still_need_yes(self):
        self.assertFalse(it.unattended("winget", False))
        self.assertTrue(it.unattended("winget", True))

    def test_only_wsl_tools_stay_out_elsewhere(self):
        tool = {"bin": "wslview", "os": ["linux"], "only_wsl": True}
        self.assertEqual(it.skip_reason(tool), "only for wsl")
        it.WSL = True
        self.assertIsNone(it.skip_reason(tool))

    def test_the_manifest_offers_wslview_only_in_wsl(self):
        manifest = it.load_json(os.path.join(it.HERE, "tools.json"))
        self.assertTrue(manifest["overrides"]["wslview"]["only_wsl"])


class ProfileTest(unittest.TestCase):
    """The stack profiles that replaced setup-devtools.js."""

    def setUp(self):
        root = tempfile.mkdtemp(prefix="install-tools-noplugins-")
        try:
            self.tools, self.manifest, _ = it.collect(root)  # no plugin cloned: the Claude-setup case
        finally:
            shutil.rmtree(root)

    def test_core_profile_stands_without_plugin_specs(self):
        _, wanted, err = it.resolve_profiles("core", self.manifest)
        self.assertIsNone(err)
        bins = [t["bin"] for t in it.by_profiles(self.tools, wanted)]
        self.assertEqual(sorted(bins), ["fd", "git", "node", "rg"])

    def test_profiles_match_the_old_setup_devtools_table(self):
        expected = {
            "nvim": {"nvim", "stylua", "lua-language-server", "luacheck"},
            "cpp": {"cmake", "ninja", "msvc", "clang-format"},
            "rust": {"cargo"},
            "web": {"pnpm"},
            "tauri": {"webview2"},
        }
        for prof, bins in expected.items():
            got = {t["bin"] for t in it.by_profiles(self.tools, {prof})}
            self.assertEqual(got, bins, prof)

    def test_tauri_implies_rust_and_web_plus_core(self):
        _, wanted, _ = it.resolve_profiles("tauri", self.manifest)
        self.assertEqual(wanted, {"core", "tauri", "rust", "web"})
        _, wanted, _ = it.resolve_profiles("all", self.manifest)
        self.assertEqual(wanted, set(self.manifest["profiles"]["names"]))

    def test_unknown_profile_is_an_error(self):
        _, _, err = it.resolve_profiles("nvim,foo", self.manifest)
        self.assertIn("foo", err)

    def test_saved_profiles_come_from_the_file(self):
        d = tempfile.mkdtemp(prefix="install-tools-profile-")
        old = it.PROFILE_FILE
        it.PROFILE_FILE = os.path.join(d, "devtools.profile")
        try:
            self.assertIsNotNone(it.resolve_profiles("saved", self.manifest)[2])
            with open(it.PROFILE_FILE, "w", encoding="utf-8") as f:
                f.write("rust,web\n")
            requested, wanted, err = it.resolve_profiles("saved", self.manifest)
            self.assertIsNone(err)
            self.assertEqual(requested, ["rust", "web"])
            self.assertIn("core", wanted)
        finally:
            it.PROFILE_FILE = old
            shutil.rmtree(d)

    def test_clang_only_while_msvc_is_missing(self):
        clang = self.tools["clang-format"]
        old = it.DETECTORS["msvc"]
        try:
            it.DETECTORS["msvc"] = lambda: "C:\\VS"
            self.assertEqual(it.fallback_not_needed(clang, self.tools), it.applies_here(self.tools["msvc"]))
            it.DETECTORS["msvc"] = lambda: None
            self.assertFalse(it.fallback_not_needed(clang, self.tools))
        finally:
            it.DETECTORS["msvc"] = old

    def test_msvc_winget_call_carries_the_workload_override(self):
        msvc = self.tools["msvc"]
        calls = []
        it.install_kind("winget", [(msvc, msvc["pkg"]["winget"])], False, lambda argv: calls.append(argv) or 0)
        self.assertEqual(calls[0][-2], "--override")
        self.assertIn("Microsoft.VisualStudio.Workload.VCTools", calls[0][-1])

    def test_a_package_list_installs_every_package(self):
        self.assertEqual(it.packages_of(["clang", "clang-format"]), ["clang", "clang-format"])
        self.assertEqual(it.packages_of("llvm"), ["llvm"])
        self.assertEqual(it.packages_of(None), [])


class WorkstationTest(unittest.TestCase):
    """Building is allowed there; the ai family and the scoop bootstrap through iex are not."""

    def setUp(self):
        root = tempfile.mkdtemp(prefix="install-tools-ws-")
        try:
            self.tools, _, _ = it.collect(root)
        finally:
            shutil.rmtree(root)
        it.ON_WORKSTATION = True

    def tearDown(self):
        it.ON_WORKSTATION = False

    def test_no_scoop_bootstrap_through_iex(self):
        calls = []
        old_which, old_run = it.shutil.which, it.run
        it.shutil.which = lambda name: None if name == "scoop" else old_which(name)
        it.run = lambda argv, dry: calls.append(argv) or 0
        try:
            self.assertFalse(it.bootstrap_scoop(dry=False, yes=True))
            if it.OS == "win":
                self.assertNotIn("scoop?", it.system_managers())
        finally:
            it.shutil.which, it.run = old_which, old_run
        self.assertEqual(calls, [])

    def test_prebuilt_tools_stay_installable(self):
        for b in ("lazygit", "nvim", "gh", "stylua", "pnpm"):
            self.assertTrue(it.applies_here(self.tools[b]) or not it.skip_reason(self.tools[b]).startswith("workstation"), b)
        self.assertEqual(it.route_for(self.tools["lazygit"], ["winget"])[0], "winget")

    def test_build_toolchains_are_installable(self):
        for b in ("cargo", "msvc", "cmake", "ninja", "tree-sitter", "zig", "cargo-audit"):
            t = self.tools[b]
            if it.OS in (t.get("os") or [it.OS]):
                self.assertIsNone(it.skip_reason(t), b)

    def test_cargo_install_is_a_route(self):
        self.assertEqual(it.route_for({"alt": {"cargo": "typos-cli"}}, ["winget"]), ("cargo", "typos-cli"))

    def test_pip_may_build_from_source(self):
        argv = it.commands_for("pip", ["codespell"], yes=False)[0]
        self.assertNotIn("--only-binary", argv)
        self.assertNotIn("--pip-args=--only-binary=:all:", argv)

    def test_tools_of_the_ai_family_alone_are_left_out(self):
        self.assertEqual(it.skip_reason({"bin": "x", "used_by": ["ai-desktop"]}), "workstation: ai family")
        self.assertEqual(it.skip_reason({"bin": "x", "used_by": ["ai.nvim", "ai-desktop"]}), "workstation: ai family")
        self.assertIsNone(it.skip_reason({"bin": "x", "used_by": ["ai.nvim", "media.nvim"]}))
        self.assertIsNone(it.skip_reason({"bin": "x"}))
        if it.OS == "win":
            self.assertEqual(it.skip_reason(self.tools["iscc"]), "workstation: ai family")
        it.ON_WORKSTATION = False
        self.assertIsNone(it.skip_reason({"bin": "x", "used_by": ["ai-desktop"]}))

    def test_an_ai_plugin_spec_does_not_reach_the_workstation(self):
        root = make_repos({"ai.nvim": [{"bin": "whisper-cli", "pkg": {"winget": "W.W"}}]})
        try:
            tools, _, _ = it.collect(root)
        finally:
            shutil.rmtree(root)
        self.assertEqual(it.skip_reason(tools["whisper-cli"]), "workstation: ai family")

    def test_main_does_not_refuse_on_the_workstation(self):
        old = os.environ.get("NVIM_MACHINE_ROLE")
        os.environ["NVIM_MACHINE_ROLE"] = "workstation"
        try:
            rc = it.main(["--only", "core", "--dry-run", "--repos-dir", tempfile.gettempdir()])
        finally:
            if old is None:
                del os.environ["NVIM_MACHINE_ROLE"]
            else:
                os.environ["NVIM_MACHINE_ROLE"] = old
        self.assertEqual(rc, 0)


class ShortTest(unittest.TestCase):
    def test_too_short_first_sentence_takes_the_second(self):
        self.assertTrue(it.short("Two things. The second one explains it.").startswith("Two things. The second"))
        self.assertTrue(it.short("x" * 200).endswith("..."))


if __name__ == "__main__":
    unittest.main()
