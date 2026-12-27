"""Audit over all own plugins: which option of a plugin's DEFAULTS is missing from its install spec
and from its documentation. Prints a Markdown table, then the missing paths per plugin. Read only.

    python audit.py <nvim-config-root> <repos-dir> [--lib <lib.nvim dir>] [--jobs N] [--check]
                    [--strict [--only <category>,...]] [--omit <plugin>,...] [--require-checkouts]
                    [--private-skips <file>] [--hint-budget S]

A plugin without `lua/*/config/DEFAULTS.lua` has no list to compare and says so. "Documented" means the
option's name appears in README.md, docs/ or doc/, a cheap proxy like the one of coverage.py. Exit 0: what is
missing is a finding, not a failure. With `--check` (the drift guard, TESTS/spec_options_spec.lua of the
nvim-config) the exit code is 1 when an option is missing from a spec, and also when a plugin's DEFAULTS could not be
read (a load error, not a table, a child that hung): such a plugin would otherwise drop out of the check unseen.
`--jobs` is how many plugins load their DEFAULTS at once (one headless nvim each, default 4). Each child gets
CHILD_TIMEOUT_S; the whole audit `--deadline` seconds (default 240), after which no child starts and a running one is
cut at the deadline: the caller can wait a fixed time longer and never has to kill a tree of children itself.

Beyond the option names the audit reads what reference.py finds in the plugin: the allowed values of a choice option
(its LuaLS types), the plugin's commands and global keymaps (its docs/BINDINGS.md). What a spec does not name of these
is printed as `Werte:`, `Befehle:` and `Keymaps:` lines. `--check` ignores them (the drift guard keeps its meaning);
`--strict` fails on them as well, `--only` limits that to the named categories (those already written out).
`--strict` also fails on a key the spec assigns that the plugin no longer has anywhere (`Veraltet:`, coverage.stale_keys)
and on a plugin segment without the line `COMMANDS AND KEYMAPS` (`Block:`).

An option whose default is nil is in no loaded table; options.py reads it from DEFAULTS.lua and the option types, and it
counts like any other option. For each missing option a line `Einfügen:` gives the text to paste into the spec and the
plugin commit that last changed the key (looked up for at most `--hint-budget` seconds, default 60, 0 for none).

`--omit` names plugins this run cannot read (private repositories in the hosted run): they are listed as omitted, never
silently dropped. `--require-checkouts` makes a plugin with a spec and no checkout a failure. `--private-skips` names a
JSON file with the exceptions of private plugins (keys NOT_IN_SPEC, VALUES_SKIP, BINDINGS_SKIP, STALE_SKIP), which
do not belong into this public repository.
"""
import json
import os
import re
import signal
import time
from functools import partial
from concurrent.futures import ThreadPoolExecutor
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import coverage  # noqa: E402
import options  # noqa: E402
import reference  # noqa: E402

CATEGORIES = ("ai", "edit", "foundation", "inspect", "navigate", "project", "view")
HERE = Path(__file__).parent
# One plugin's DEFAULTS load in well under a second; a child that takes this long hangs.
CHILD_TIMEOUT_S = 30
DEADLINE_S = 240


def child_cmd(repo, lib):
    """The child that prints the option paths (a seam for the tests)."""
    return ["nvim", "--headless", "-u", "NONE", "-l", str(HERE / "defaults_paths.lua"), str(repo), str(lib)]


class LoadError(str):
    """Why a plugin's DEFAULTS could not be read (a load error, not a table, a timeout): a failure, not a gap."""


def kill_tree(proc):
    """End `proc` and everything it started; only this PID, never by image name."""
    if os.name == "nt":
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], capture_output=True)
    else:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            pass
    try:
        proc.kill()
    except OSError:
        pass


# Paths the spec comparison leaves out: no option of setup(), or a spelling this tool cannot see. A prefix ending in a
# dot takes what is under it, any other prefix also the name itself. Listed so a new gap is still a finding.
NOT_IN_SPEC = {
    # The `project` table of .testing.lua: setup() refuses it, a commented line would invite the mistake.
    "testing": ("project",),
    # Keys with a dot in their name, written ["math.ceil"] in the spec; the path split cannot see them.
    "recommender": ("custom_aliases.",),
    # The module has its options under a field the path list names DEFAULTS; the spec sets them as `opts.key = ...`.
    "runtime-analysis": ("DEFAULTS",),
    "docmap": ("progress_style",),
    # Set by `:File! open` for that one call; as a setting it would drop unsaved changes at every step.
    "fileops": ("cycle.discard",),
    # Set by the plugin for its own searches; the types call them internal, not user options.
    "filetree": ("refs.scan.rg_timeout_ms", "refs.scan.sweep"),
    # Set per run by `translate_markdown` and the chunk wrapper, never configured.
    "language": ("translate.run_id",),
}


# Options whose value list reference.value_lists takes from a same-named field of another table: no list of the option.
VALUES_SKIP = {
    # Handed to hover.nvim as a window border; the list found is the one of `table.render.border`.
    "markdown": ("hover.border",),
    # Typed as Pickers.Engine, but the native engine does not take itself as its fallback (engines/native.lua).
    "pickers": ("native.fallback",),
}


# Commands and keymaps of a plugin's docs/BINDINGS.md that the heuristic of reference.bindings takes for its own global
# ones although they are not: keys of a buffer the plugin opens, a command of another plugin named in prose.
BINDINGS_SKIP = {
    # Prose about replacer.nvim's `:Replace`, which recommender calls.
    "recommender": ("Replace",),
    # Keys of reposcope's prompt and list windows.
    "reposcope": ("<Esc>", "<C-w>"),
    # Keys of sandbox's list buffers (container, image, volume, network).
    "sandbox": ("<CR>", "s", "x", "X", "r", "p", "P", "h", "t", "D", "R"),
    # Keys of the tree buffer.
    "filetree": ("/", "i", "m"),
    # The float of a diff (`view = "float"`).
    "diff": ("q",),
    # Prose about mdview.nvim's `:MDView`, named as an example of the same command shape.
    "runtime-analysis": ("MDView",),
}


# Keys a spec assigns that the plugin takes without a default (so no DEFAULTS path has them): `Veraltet:` skips them.
# One entry per plugin, with the reason next to it.
STALE_SKIP = {
    # The segment holds a disabled block of another plugin (learn-cli.nvim) with its own key.
    "terminal": ("exercises_path",),
}


def load_private_skips(path):
    """Add the exceptions of private plugins from a JSON file to the tables above."""
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    for key, table_ in (
        ("NOT_IN_SPEC", NOT_IN_SPEC),
        ("VALUES_SKIP", VALUES_SKIP),
        ("BINDINGS_SKIP", BINDINGS_SKIP),
        ("STALE_SKIP", STALE_SKIP),
    ):
        for name, values in data.get(key, {}).items():
            table_[name] = tuple(table_.get(name, ())) + tuple(values)


def introduced_by(repo, key):
    """The commit of the plugin that last changed how often `key` occurs in its DEFAULTS.lua, else in lua/; or None."""
    for pathspec in ("lua/*/config/DEFAULTS.lua", "lua"):
        try:
            res = subprocess.run(
                ["git", "-C", str(repo), "log", "-S" + key, "--format=%h", "-1", "--", pathspec],
                capture_output=True, text=True, timeout=10,
            )
        except (OSError, subprocess.TimeoutExpired):
            return None
        if res.returncode == 0 and res.stdout.strip():
            return res.stdout.split()[0]
    return None


def paste_lines(repo, rows, paths, lib, budget_end):
    """`path -> line to paste  [commit]` for the missing `paths`."""
    typed = options.typed_options(repo)
    aliases, fields = reference.types_for(repo, lib)
    values, _ = reference.value_lists(rows, aliases, fields)
    out = []
    for path in paths:
        sha = introduced_by(repo, path.split(".")[-1]) if time.monotonic() < budget_end else None
        line = options.paste_line(path, rows, typed, values.get(path, ()))
        out.append(f"{path}: {line}" + (f"  [{sha}]" if sha else ""))
    return out


def classify(text):
    """Rows of a child's output; None without a DEFAULTS file; a LoadError when it could not be read."""
    rows = [r for r in text.split("\n") if r.strip()]
    if not rows:
        return LoadError("no output from the child nvim")
    marker = rows[0].split("\t")[0]
    if marker == "NO_DEFAULTS_FILE":
        return None
    if marker in coverage.NOT_OPTIONS:
        return LoadError(rows[0].replace("\t", ": ", 1))
    return rows


def default_rows(repo, lib, deadline=None):
    """`path<TAB>type<TAB>value` of every option; None when the plugin has no DEFAULTS file; a LoadError when its
    DEFAULTS could not be read in time. `deadline` is a time.monotonic() value no child may run past."""
    timeout = CHILD_TIMEOUT_S
    if deadline is not None:
        timeout = min(timeout, deadline - time.monotonic())
        if timeout <= 0:
            return LoadError("not checked: the audit's deadline ran out first")
    cmd = child_cmd(repo, lib)
    extra = {} if os.name == "nt" else {"start_new_session": True}
    try:
        proc = subprocess.Popen(
            cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding="utf-8", errors="replace", **extra
        )
    except OSError as e:
        return LoadError(f"the child could not start: {e}")
    try:
        out, err = proc.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        kill_tree(proc)
        try:
            # A survivor that still holds the pipes must not hang the audit here.
            proc.communicate(timeout=10)
        except subprocess.TimeoutExpired:
            pass
        return LoadError(f"the child nvim did not finish within {timeout:.0f} s and was stopped")
    # `print` of a headless nvim goes to stderr.
    return classify(out + err)


def docs_text(repo):
    """Everything a user can read about the plugin."""
    parts = []
    for path in [repo / "README.md", *sorted((repo / "docs").rglob("*.md")), *sorted((repo / "doc").glob("*.txt"))]:
        if path.is_file():
            parts.append(path.read_text(encoding="utf-8", errors="replace"))
    return "\n".join(parts)


def undocumented(rows, docs):
    """The option paths whose last segment appears nowhere in `docs`."""
    missing = []
    for row in rows:
        path = row.split("\t")[0]
        if not coverage.checkable(path):
            continue
        if not re.search(r"(?<![\w])" + re.escape(path.split(".")[-1]) + r"(?![\w])", docs):
            missing.append(path)
    return missing


def without_exempt(name, paths):
    """`paths` without what NOT_IN_SPEC leaves out for the plugin `name`."""
    def exempt(path):
        for prefix in NOT_IN_SPEC.get(name, ()):
            if path.startswith(prefix) if prefix.endswith(".") else path == prefix or path.startswith(prefix + "."):
                return True
        return False

    return [p for p in paths if not exempt(p)]


def reference_gaps(name, seg, rows, repo, lib):
    """What the spec does not name of the plugin's value lists, commands and keymaps (reference.py)."""
    aliases, fields = reference.types_for(repo, lib)
    value_map, ambiguous = reference.value_lists(rows, aliases, fields)
    value_map = {p: v for p, v in value_map.items() if p not in VALUES_SKIP.get(name, ())}
    found = reference.bindings(repo)
    commands, keymaps = [], []
    if found is not None:
        skip = BINDINGS_SKIP.get(name, ())
        found = ([c for c in found[0] if c not in skip], [k for k in found[1] if k not in skip])
        commands, keymaps = reference.missing_bindings(seg, found)
    values = reference.missing_values(seg, value_map)
    return {
        "values": {p: v for p, v in values.items() if p in without_exempt(name, [p])},
        "value_lists": len(value_map),
        "ambiguous": ambiguous,
        "commands": commands,
        "keymaps": keymaps,
        "no_bindings": found is None,
    }


def audit(config_root, repos, lib, rows_of=default_rows, jobs=4, omit=(), hint_budget=60):
    """One record per plugin that has a spec, sorted by name. `jobs` plugins load their DEFAULTS at once."""
    records, found = [], []
    for category in CATEGORIES:
        spec = config_root / "lua/plugins/personal/specs" / f"{category}.lua"
        if not spec.is_file():
            continue
        for name, seg in coverage.segments(spec.read_text(encoding="utf-8")).items():
            repo = repos / f"{name}.nvim"
            if name in omit:
                records.append({"name": name, "category": category, "state": "omitted"})
                continue
            if not repo.is_dir():
                records.append({"name": name, "category": category, "state": "no checkout"})
                continue
            found.append((name, category, seg, repo))
    # The time is all in the child nvims (one per plugin), so threads are enough.
    with ThreadPoolExecutor(max_workers=max(1, jobs)) as pool:
        all_rows = list(pool.map(lambda f: rows_of(f[3], lib), found))
    hint_end = time.monotonic() + hint_budget
    for (name, category, seg, repo), rows in zip(found, all_rows):
        if rows is None:
            records.append({"name": name, "category": category, "state": "no DEFAULTS"})
            continue
        if isinstance(rows, LoadError):
            records.append({"name": name, "category": category, "state": "error", "error": str(rows)})
            continue
        all_options = rows + options.nil_rows(repo, rows)
        missing = without_exempt(name, coverage.missing_paths(seg, all_options))
        records.append(
            {
                "name": name,
                "category": category,
                "state": "ok",
                "options": len(all_options),
                "spec": missing,
                "lines": paste_lines(repo, all_options, missing, lib, hint_end),
                "docs": undocumented(all_options, docs_text(repo)),
                "stale": coverage.stale_keys(seg, all_options, STALE_SKIP.get(name, ()), coverage.source_words(repo)),
                "no_block": not coverage.has_block(seg),
                **reference_gaps(name, seg, rows, repo, lib),
            }
        )
    return sorted(records, key=lambda r: r["name"])


def reference_found(record):
    """Whether a record has a gap in the value lists, commands or keymaps."""
    return bool(
        record.get("values")
        or record.get("commands")
        or record.get("keymaps")
        or record.get("stale")
        or record.get("no_block")
    )


def table(records):
    out = [
        "| Plugin | Kategorie | Optionen | fehlt in der Spec | fehlt in der Doku | Werte fehlen | Befehle fehlen "
        "| Keymaps fehlen |",
        "|---|---|---:|---:|---:|---:|---:|---:|",
    ]
    for r in records:
        if r["state"] != "ok":
            out.append(f"| {r['name']} | {r['category']} | {r['state']} | | | | | |")
        else:
            out.append(
                f"| {r['name']} | {r['category']} | {r['options']} | {len(r['spec'])} | {len(r['docs'])} "
                f"| {len(r.get('values', {}))} | {len(r.get('commands', []))} | {len(r.get('keymaps', []))} |"
            )
    return "\n".join(out)


def main(argv):
    if len(argv) < 2 or argv[0].startswith("-") or argv[1].startswith("-"):
        print(__doc__)
        return 2
    only = argv[argv.index("--only") + 1].split(",") if "--only" in argv else None
    unknown = [c for c in only or () if c not in CATEGORIES]
    if unknown:
        print("unknown category: " + ", ".join(unknown) + " (known: " + ", ".join(CATEGORIES) + ")")
        return 2
    config_root, repos = Path(argv[0]), Path(argv[1])
    omit = tuple(argv[argv.index("--omit") + 1].split(",")) if "--omit" in argv else ()
    if "--private-skips" in argv:
        load_private_skips(argv[argv.index("--private-skips") + 1])
    lib = Path(argv[argv.index("--lib") + 1]) if "--lib" in argv else repos / "lib.nvim"
    jobs = int(argv[argv.index("--jobs") + 1]) if "--jobs" in argv else 4
    budget = float(argv[argv.index("--deadline") + 1]) if "--deadline" in argv else DEADLINE_S
    rows_of = partial(default_rows, deadline=time.monotonic() + budget)
    hint_budget = float(argv[argv.index("--hint-budget") + 1]) if "--hint-budget" in argv else 60
    records = audit(config_root, repos, lib, rows_of, jobs=jobs, omit=omit, hint_budget=hint_budget)
    if not records:
        # A wrong root finds no spec file; an empty table must not read as a pass.
        print(f"no plugin spec under {config_root / 'lua/plugins/personal/specs'}")
        return 2
    print(table(records))
    omitted = [r["name"] for r in records if r["state"] == "omitted"]
    if omitted:
        print("\nAusgelassen (nicht gelesen, prüft der lokale Lauf): " + ", ".join(omitted))
    unfetched = [r["name"] for r in records if r["state"] == "no checkout"]
    if unfetched and "--require-checkouts" in argv:
        print("\nOhne Checkout (nicht geprüft): " + ", ".join(unfetched))
    for r in records:
        if r["state"] == "error":
            print(f"\n### {r['name']}\n")
            print("Fehler: " + r["error"])
        if r["state"] == "ok" and (r["spec"] or r["docs"] or reference_found(r)):
            print(f"\n### {r['name']}\n")
            if r["spec"]:
                print("Spec: " + ", ".join(f"`{p}`" for p in r["spec"]))
                for line in r.get("lines", ()):
                    print("Einfügen: " + line)
            if r["docs"]:
                print("Doku: " + ", ".join(f"`{p}`" for p in r["docs"]))
            if r.get("values"):
                gaps = [f"`{p}` ohne " + ", ".join(f'"{v}"' for v in vs) for p, vs in r["values"].items()]
                print("Werte: " + "; ".join(gaps))
            if r.get("commands"):
                print("Befehle: " + ", ".join(f"`:{c}`" for c in r["commands"]))
            if r.get("keymaps"):
                print("Keymaps: " + ", ".join(f"`{k}`" for k in r["keymaps"]))
            if r.get("stale"):
                print("Veraltet: " + ", ".join(f"`{k}`" for k in r["stale"]))
            if r.get("no_block"):
                print(f"Block: die Zeile `{coverage.BLOCK_MARK}` fehlt im Segment")
    failed = any((r["state"] == "ok" and r["spec"]) or r["state"] == "error" for r in records)
    if "--require-checkouts" in argv:
        failed = failed or bool(unfetched)
    if "--strict" in argv:
        # Also the value lists, commands and keymaps. `--only a,b` holds only these categories to it, so a category
        # that is done stays done while the others are still being written.
        failed = failed or any(reference_found(r) for r in records if only is None or r["category"] in only)
    if ("--check" in argv or "--strict" in argv or "--require-checkouts" in argv) and failed:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
