"""Clone `main` of every own plugin that has an install spec (and lib.nvim), for the hosted spec-options run.

    python fetch.py <nvim-config-root> <target-dir> [--omit <plugin>,...] [--base <url>]

A full clone, so audit.py can name the commit that brought an option. A plugin that cannot be cloned makes the run
fail (exit 1) after the others were tried; it must not drop out unseen.
"""
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import audit  # noqa: E402
import coverage  # noqa: E402

BASE = "https://github.com/WKDSteve"
CLONE_TIMEOUT_S = 300


def plugin_names(config_root, omit=()):
    """The plugins with an install spec, without the omitted ones, plus lib."""
    names = {"lib"}
    for category in audit.CATEGORIES:
        spec = Path(config_root) / "lua/plugins/personal/specs" / f"{category}.lua"
        if spec.is_file():
            names.update(coverage.segments(spec.read_text(encoding="utf-8")))
    return sorted(names - set(omit))


def clone(base, name, target):
    """True when `<base>/<name>.nvim` is in `<target>/<name>.nvim`."""
    try:
        res = subprocess.run(
            ["git", "clone", "--quiet", f"{base}/{name}.nvim", str(Path(target) / f"{name}.nvim")],
            capture_output=True, text=True, timeout=CLONE_TIMEOUT_S,
        )
    except (OSError, subprocess.TimeoutExpired) as e:
        print(f"{name}: not fetched: {e}")
        return False
    if res.returncode != 0:
        print(f"{name}: not fetched: {res.stderr.strip()}")
    return res.returncode == 0


def main(argv):
    if len(argv) < 2 or argv[0].startswith("-") or argv[1].startswith("-"):
        print(__doc__)
        return 2
    omit = tuple(argv[argv.index("--omit") + 1].split(",")) if "--omit" in argv else ()
    base = argv[argv.index("--base") + 1] if "--base" in argv else BASE
    names = plugin_names(argv[0], omit)
    if names == ["lib"]:
        print(f"no plugin spec under {argv[0]}")
        return 2
    failed = [name for name in names if not clone(base, name, argv[1])]
    print(f"fetched {len(names) - len(failed)} of {len(names)}" + (", omitted: " + ", ".join(omit) if omit else ""))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
