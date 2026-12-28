"""Coverage check: is every option path from a plugin's DEFAULTS present
(active or commented out) inside that plugin's spec segment?

usage: python coverage.py <worktree> <paths-dir> <category> [plugin ...]

A path like `features.cwd_sync.enabled` counts as covered when its LAST segment
(`enabled`) appears as `enabled =` in the segment AND its parent segment
(`cwd_sync`) appears as `cwd_sync =` -- a cheap, indentation-free proxy for
"the right key at the right place".
"""
import re
import sys
from pathlib import Path

# The spec of an own plugin. The owner is any: a rename (StefanBartl -> WKDSteve) must not make
# every plugin silently disappear from the check.
ID_RE = re.compile(r'^(?: {4}| {6})(?:-- )?"([\w.\-]+)/([A-Za-z0-9_.\-]+)",\s*$')
OWN_OWNERS = {"wkdsteve", "stefanbartl"}
NOT_OPTIONS = ("NO_DEFAULTS_FILE", "LOAD_ERROR", "NOT_A_TABLE")


def segments(text):
    """The spec text of each own plugin, by name without `.nvim`."""
    lines = text.split("\n")
    starts = []  # (line_index, plugin_name)
    depth_skip = 0
    for i, ln in enumerate(lines):
        stripped = ln.strip()
        if depth_skip:
            depth_skip += stripped.count("{") - stripped.count("}")
            continue
        if re.match(r"^\s*dependencies\s*=\s*\{\s*$", ln):
            depth_skip = 1
            continue
        m = ID_RE.match(ln)
        if m and m.group(1).lower() in OWN_OWNERS:
            starts.append((i, m.group(2).replace(".nvim", "")))
    found = {}
    for n, (i, name) in enumerate(starts):
        end = starts[n + 1][0] if n + 1 < len(starts) else len(lines)
        found[name] = "\n".join(lines[i:end])
    return found


def has_key(seg, key):
    return re.search(r"(?<![\w.])" + re.escape(key) + r"\s*=", seg) is not None


def checkable(path):
    """Numeric or odd keys cannot be checked this way."""
    return all(re.match(r"^[A-Za-z_][\w]*$", p) for p in path.split("."))


def missing_paths(seg, rows):
    """The rows' option paths that the segment does not hold."""
    missing = []
    for r in rows:
        path = r.split("\t")[0]
        if not checkable(path):
            continue
        parts = path.split(".")
        ok = has_key(seg, parts[-1])
        if ok and len(parts) > 1:
            ok = has_key(seg, parts[-2])
        if not ok:
            missing.append(path)
    return missing


# Keys of a lazy.nvim spec and of a key mapping: assigned in a segment but no option of the plugin.
LAZY_KEYS = frozenset(
    "lazy priority config event cmd keys opts dependencies branch name ft build init version enabled main submodules "
    "dev cond import module pin tag commit url dir optional specs desc mode silent noremap expr nowait remap buffer "
    "callback id true false nil".split()
)
BLOCK_MARK = "COMMANDS AND KEYMAPS"
ASSIGN = re.compile(r"^\s*(?:--+\s*)?([A-Za-z_]\w*)\s*=(?!=)\s*\S")


def source_words(repo):
    """Every word of the Lua files of a plugin checkout."""
    words = set()
    for path in Path(repo).joinpath("lua").rglob("*.lua"):
        words.update(re.findall(r"\w+", path.read_text(encoding="utf-8", errors="replace")))
    return words


def has_block(seg):
    """Whether the segment carries the line the convention of TOOLS/spec-full-options.md asks for."""
    return BLOCK_MARK in seg


def stale_keys(seg, rows, skip=(), source_words=frozenset()):
    """Keys the segment assigns (active or commented) that no option path of the plugin has: an option the plugin
    removed. Lazy-spec keys, `local` lines and `skip` (a reason belongs next to the entry) are left out; a key in a
    commented line counts only when it stands right after the comment marker, so prose is not read as an option.
    A key inside a table that DEFAULTS holds only as a leaf (a list or an empty table, whose fields the plugin
    declares elsewhere) is not judged. `source_words` is every word of the plugin's Lua code: a key the code still
    mentions anywhere is no removed option (a module the plugin sets up apart from its DEFAULTS, a nested field)."""
    known = {part for r in rows for part in r.split("\t")[0].split(".")}
    paths = {r.split("\t")[0]: (r.split("\t") + ["", ""])[1] for r in rows}
    scalar = {"string", "number", "boolean", "nil"}
    leaf_tables = {
        path.split(".")[-1]
        for path, typ in paths.items()
        if typ not in scalar and not any(other.startswith(path + ".") for other in paths)
    }
    stale, stack = [], []
    for line in seg.split("\n"):
        text = re.sub(r"^\s*--+ ?", "", line) if line.lstrip().startswith("--") else line
        text = re.sub(r'"[^"]*"|\'[^\']*\'', '""', text)
        text = re.sub(r"\s--.*$", "", text)
        m = ASSIGN.match(line)
        if m:
            key = m.group(1)
            inside_leaf = any(k in leaf_tables for k in stack if k)
            prose = line.lstrip().startswith("--") and re.match(r"^\s*--+\s{0,3}\S", line) is None
            if (
                key not in LAZY_KEYS
                and key not in skip
                and key not in known
                and key not in source_words
                and key != "local"
                and not inside_leaf
                and not prose
                and key not in stale
            ):
                stale.append(key)
        opens, closes = text.count("{"), text.count("}")
        if opens > closes:
            opened = re.match(r"^\s*(?:--+\s*)?(?:\[\s*\"?(\w+)\"?\s*\]|([A-Za-z_]\w*))\s*=\s*\{", line)
            name = (opened.group(1) or opened.group(2)) if opened else None
            stack.extend([name] + [None] * (opens - closes - 1))
        elif closes > opens:
            del stack[max(0, len(stack) - (closes - opens)) :]
    return stale


def main(argv):
    wt, paths_dir, category = Path(argv[0]), Path(argv[1]), argv[2]
    only = set(argv[3:])
    spec_file = wt / "lua/plugins/personal/specs" / f"{category}.lua"
    total_missing = 0
    for name, seg in segments(spec_file.read_text(encoding="utf-8")).items():
        if only and name not in only:
            continue
        pf = paths_dir / f"{name}.txt"
        if not pf.exists():
            print(f"{name}: no paths file ({pf.name})")
            continue
        rows = [r for r in pf.read_text(encoding="utf-8").split("\n") if r.strip()]
        if rows and rows[0].split("\t")[0] in NOT_OPTIONS:
            print(f"{name}: SKIPPED ({rows[0].split(chr(9))[0]})")
            continue
        missing = missing_paths(seg, rows)
        total_missing += len(missing)
        print(f"{name}: {len(rows) - len(missing)}/{len(rows)} covered, {len(missing)} missing")
        for p in missing:
            print("   -", p)
    print("TOTAL MISSING:", total_missing)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
