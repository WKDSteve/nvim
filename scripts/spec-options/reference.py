"""What a plugin offers beyond its option names: the allowed values of a choice option and its commands and keymaps.

Both come from the plugin itself, never from the spec:

- Values: the string literals of an option's type, read from the plugin's LuaLS annotations. A field
  `---@field mode? "float"|"split"` or `---@field mode? My.Mode` with `---@alias My.Mode "float"|"split"` (inline or as
  `---| "float"` lines) gives `mode` the values float and split. A field is matched to an option path by its name (the
  last path segment); when fields of that name disagree, the class name has to contain the parent segment, else the
  option counts as ambiguous and is left out (listed, so a gap of the plugin's typing is still visible).
- Commands and keymaps: the plugin's `docs/BINDINGS.md` (the file `:Bindings` reads). A command is a backticked
  `:Name` at the start of a table row; a keymap is the backticked first cell of a row in a table whose first header
  cell names a key. A section whose heading says the maps are buffer-local, or that only live inside a window of the
  plugin, is left out: the spec lists what reaches the user's editor, not the keys of a picker.

`missing_values(seg, rows, fields)` and `missing_bindings(seg, bindings)` say what a spec segment does not mention.
"""
import functools
import re
from pathlib import Path

LITERAL = re.compile(r"""^(?:'"([^"']*)"'|"([^"]*)"|'([^']*)')$""")
ALIAS_INLINE = re.compile(r"^\s*---@alias\s+([\w.]+)\s+(.+?)\s*$")
ALIAS_OPEN = re.compile(r"^\s*---@alias\s+([\w.]+)\s*$")
ALIAS_MEMBER = re.compile(r"^\s*---\|\s*(\S+)")
CLASS = re.compile(r"^\s*---@class\s+(?:\(\w+\)\s*)?([\w.]+)")
FIELD = re.compile(r"^\s*---@field\s+(?:(?:public|private|protected|package)\s+)?([\w]+)\??\s+(.+?)\s*$")


MEMBER = re.compile(
    r"""'"[^"']*"'|"[^"]*"|'[^']*'|fun\([^)]*\)(?:\s*:\s*[\w.?]+)?|\{[^}]*\}|\([^)]*\)(?:\[\])?"""
    r"""|[\w.]+(?:<[^>]*>)?(?:\[\])*\??"""
)
CONTINUE = re.compile(r"\s*\|\s*")


def split_union(text):
    """Members of a union type (`"a"|"b"|My.Alias`); the description that follows the type is dropped."""
    members, pos = [], 0
    text = text.strip()
    while True:
        m = MEMBER.match(text, pos)
        if not m:
            break
        members.append(m.group(0))
        pos = m.end()
        c = CONTINUE.match(text, pos)
        if not c:
            break
        pos = c.end()
    return members


def literal(member):
    """The string of a literal member (`"x"`, `'x'`, `'"x"'`), else None. A trailing `?` is not part of it."""
    m = LITERAL.match(member.rstrip("?"))
    if not m:
        return None
    return next(g for g in m.groups() if g is not None)


def read_types(files):
    """`(aliases, fields)` from LuaLS annotations: aliases name -> member list, fields leaf -> [(class, type)]."""
    aliases, fields = {}, {}
    for path in files:
        try:
            lines = Path(path).read_text(encoding="utf-8", errors="replace").split("\n")
        except OSError:
            continue
        cls, open_alias = None, None
        for line in lines:
            if open_alias:
                m = ALIAS_MEMBER.match(line)
                if m:
                    aliases[open_alias].append(m.group(1))
                    continue
                if re.match(r"^\s*---(?!@)", line):
                    continue
                open_alias = None
            m = ALIAS_OPEN.match(line)
            if m:
                open_alias = m.group(1)
                aliases[open_alias] = []
                continue
            m = ALIAS_INLINE.match(line)
            if m:
                aliases[m.group(1)] = split_union(m.group(2))
                continue
            m = CLASS.match(line)
            if m:
                cls = m.group(1)
                continue
            m = FIELD.match(line)
            if m and cls:
                fields.setdefault(m.group(1), []).append((cls, m.group(2)))
                continue
            if not line.strip().startswith("---"):
                cls = None if line.strip() and not line.strip().startswith("--") else cls
    return aliases, fields


def values_of(type_text, aliases, seen=None):
    """The string literals a type allows, through aliases; empty when it allows none."""
    seen = seen or set()
    out = []
    for member in split_union(type_text):
        lit = literal(member)
        if lit is not None:
            out.append(lit)
            continue
        name = member.rstrip("?")
        if name in aliases and name not in seen:
            seen.add(name)
            for v in values_of(" | ".join(aliases[name]), aliases, seen):
                if v not in out:
                    out.append(v)
    return out


def lua_files(repo):
    return sorted(p for p in (Path(repo) / "lua").rglob("*.lua") if "TESTS" not in p.parts)


@functools.lru_cache(maxsize=None)
def lib_aliases(lib):
    """lib.nvim's aliases, read once per audit (every plugin asks for them)."""
    return read_types(lua_files(lib))[0]


def types_for(repo, lib=None):
    """Aliases of the plugin and of lib.nvim (a plugin may name a lib type); fields of the plugin only."""
    aliases, fields = read_types(lua_files(repo))
    if lib is not None and Path(lib) != Path(repo):
        aliases = {**lib_aliases(str(lib)), **aliases}
    return aliases, fields


def norm(s):
    return re.sub(r"[^a-z0-9]", "", s.lower())


def value_lists(rows, aliases, fields):
    """`({path: [values]}, [ambiguous paths])` for the option paths of `rows` (`path<TAB>type<TAB>value`)."""
    found, ambiguous = {}, []
    for row in rows:
        parts = row.split("\t")
        if len(parts) < 2 or parts[1] == "table":
            continue
        path = parts[0]
        segs = path.split(".")
        # Every field of that name takes part, also one without literals: a key `status` (a keymap string) must
        # not take the values of another class's `status`.
        cands = [(cls, values_of(typ, aliases)) for cls, typ in fields.get(segs[-1], [])]
        if not any(v for _, v in cands):
            continue
        sets = {tuple(sorted(v)) for _, v in cands}
        if len(sets) > 1 and len(segs) > 1:
            # The class whose name holds the most of the path's parent segments (`keys.dashboard.view` ->
            # `Tasks.Keys.Dashboard` over `Tasks.Dashboard`); a tie between disagreeing fields stays ambiguous.
            def score(cls):
                return sum(1 for seg in segs[:-1] if norm(seg) and norm(seg) in norm(cls))

            best = max(score(c[0]) for c in cands)
            if best > 0:
                cands = [c for c in cands if score(c[0]) == best]
                sets = {tuple(sorted(v)) for _, v in cands}
        if len(sets) > 1:
            ambiguous.append(path)
            continue
        vals = cands[0][1]
        # A string default outside the list means the field is another one of the same name (a key `view = "v"` is
        # no view mode): left out rather than guessed.
        default = parts[2][1:-1] if len(parts) > 2 and parts[1] == "string" and parts[2].startswith('"') else None
        if vals and (default is None or default in vals):
            found[path] = vals
    return found, ambiguous


def key_blocks(seg, key):
    """Each line that assigns `key` (active or commented) together with the comment lines right above it."""
    lines = seg.split("\n")
    pat = re.compile(r"^\s*(?:--\s*)*(?:\[\s*[\"'])?" + re.escape(key) + r"(?:[\"']\s*\])?\s*=")
    # Another option's line ends the block; `-- true = on` is prose about values, not an option.
    assign = re.compile(r"^\s*(?:--\s*)*(?!(?:true|false|nil)\b)(?:\w+|\[[^\]]+\])\s*=(?!=)")
    blocks = []
    for i, line in enumerate(lines):
        if not pat.match(line):
            continue
        j = i - 1
        while j >= 0 and lines[j].strip().startswith("--") and not assign.match(lines[j]):
            j -= 1
        blocks.append("\n".join(lines[j + 1 : i + 1]))
    return blocks


def missing_values(seg, value_map):
    """`{path: [values not named]}` for the options whose description block does not name all their values."""
    out = {}
    for path, vals in value_map.items():
        blocks = key_blocks(seg, path.split(".")[-1])
        if not blocks:
            continue  # the option itself is missing: coverage.py reports that
        best = None
        for block in blocks:
            gone = [v for v in vals if not re.search(r"[\"']" + re.escape(v) + r"[\"']", block)]
            if best is None or len(gone) < len(best):
                best = gone
        if best:
            out[path] = best
    return out


# A header cell that names the key column.
KEY_HEADER = re.compile(r"^(?:default\s+)?(?:key|keys|key\(s\)|keymap|keymaps|mapping|mappings|lhs|map|taste|tasten)(?:\s|$)")
# A heading (or the prose under it) that puts its keys inside a window, buffer or view of the plugin.
LOCAL = re.compile(
    r"buffer-local|buffer local|component-local|\blocal\b|\bbuffer\b|\bwindow\b|\bpicker\b|\bpanel\b|\bfloat\b|"
    r"\bdashboard\b|\bpopup\b|\bpreview\b|\bprompt\b|\bview\b|\bmenu\b|\bcompanion\b|\binfocard\b|\bviewer\b|\bansicht\b|"
    r"nicht von|not from|not typed|internal|\bcount\b|\bwhy\b",
    re.I,
)
# A section of names that are no longer registered.
GONE = re.compile(r"migration|\bold\b|removed|deprecated|formerly|retired|\bgone\b|\balt\b|entfernt", re.I)
# A user command starts with an upper-case letter (Neovim refuses any other).
COMMAND = re.compile(r"^\|\s*`:([A-Z]\w*)")
PROSE_COMMAND = re.compile(r"`:([A-Z]\w*)")
NOT_A_KEY = {"false", "true", "nil", "off", "none", "—", "-"}


def cells(line):
    return [c.strip() for c in line.strip().strip("|").split("|")]


def registered(repo, name):
    """Whether the plugin's sources name `name` as a string (a command found in prose must really be the plugin's)."""
    pat = re.compile(r"[\"']" + re.escape(name) + r"[\"']")
    for sub in ("lua", "plugin"):
        for p in (Path(repo) / sub).rglob("*.lua"):
            if pat.search(p.read_text(encoding="utf-8", errors="replace")):
                return True
    return False


def bindings(repo):
    """`(commands, keymaps)` of a plugin as its docs/BINDINGS.md lists them; None without that file.

    Commands: a table row that starts with a backticked `:Name`, a heading that names one, and a backticked `:Name` in
    the prose of a section about commands when the plugin's sources name it. Keymaps: the first backticked cell of a
    row in a key table (or its `Default` column when the first column names an action), outside the sections LOCAL
    matches and outside a section whose prose says its keys are buffer-local."""
    path = Path(repo) / "docs" / "BINDINGS.md"
    if not path.is_file():
        return None
    commands, keymaps, prose = [], [], []
    heads, prose_local, key_col = {}, False, None
    for line in path.read_text(encoding="utf-8", errors="replace").split("\n"):
        m = re.match(r"^(#+)\s+(.*)$", line)
        if m:
            level = len(m.group(1))
            heads = {k: v for k, v in heads.items() if k < level}
            heads[level] = m.group(2)
            prose_local, key_col = False, None
            for name in PROSE_COMMAND.findall(m.group(2)):
                if not GONE.search(m.group(2)) and name not in commands:
                    commands.append(name)
            continue
        path_text = " / ".join(v for k, v in sorted(heads.items()) if k > 1)
        if not line.startswith("|"):
            if line.strip():
                key_col = None
                prose_local = prose_local or bool(re.search(r"buffer-local|buffer local", line, re.I))
                if re.search(r"command", path_text, re.I) and not GONE.search(path_text):
                    prose += PROSE_COMMAND.findall(line)
            continue
        m = COMMAND.match(line)
        if m:
            if not GONE.search(path_text) and m.group(1) not in commands:
                commands.append(m.group(1))
            continue
        if re.match(r"^\|\s*:?-", line):
            continue
        head = [c.lower() for c in cells(line)]
        keyish = [i for i, c in enumerate(head) if KEY_HEADER.match(c)]
        if keyish or "default" in head:
            # A header row. The key column is the one named like a key, wherever it stands (`| Mode | Key |`), else
            # the `Default` column of an action table. A table with a buffer column lists keys of the plugin's buffers.
            if "buffer" in head:
                key_col = None
            elif keyish:
                key_col = keyish[0]
            else:
                key_col = head.index("default")
            continue
        if key_col is not None and not prose_local and not LOCAL.search(path_text):
            row = cells(line)
            if key_col < len(row):
                for key in re.findall(r"`([^`]+)`", row[key_col])[:1]:
                    # `:w` names a command the buffer answers, `keymaps.x = false` an option.
                    if key.lower() in NOT_A_KEY or key.startswith(":") or " = " in key:
                        continue
                    if key not in keymaps:
                        keymaps.append(key)
    for name in prose:
        if name not in commands and registered(repo, name):
            commands.append(name)
    return commands, keymaps


def missing_bindings(seg, cmds_keys):
    """`(commands, keymaps)` the spec segment does not name."""
    commands, keymaps = cmds_keys
    cmds = [c for c in commands if not re.search(r"(:|[\"'])" + re.escape(c) + r"(?![\w])", seg)]
    keys = [k for k in keymaps if k not in seg]
    return cmds, keys
