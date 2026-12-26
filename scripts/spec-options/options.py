"""What a plugin's option types say beyond the values of DEFAULTS.lua: the options whose default is nil (no table
holds them, so loading DEFAULTS never shows them), the description of an option, and the line to paste for a gap.

A nil default is found in two places: a `key = nil` line (active or commented) of DEFAULTS.lua, and an optional
field (`name?` or `T|nil`) of the config class that DEFAULTS is annotated with, followed through nested classes.
"""
import re
from pathlib import Path

import reference

CLASS = re.compile(r"^\s*---@class\s+(?:\(\w+\)\s*)?([\w.]+)(?:\s*:\s*([\w.]+(?:\s*,\s*[\w.]+)*))?")
FIELD = re.compile(r"^\s*---@field\s+(?:(?:public|private|protected|package)\s+)?([A-Za-z_]\w*)(\??)\s+(.+?)\s*$")
ROOT = re.compile(r"^\s*---@(?:type|class)\s+(?:\(\w+\)\s*)?([\w.]+)")
TABLE_START = re.compile(r"^(?:return\s*\{|(?:local\s+)?[\w.]+\s*=\s*\{)")
NIL_LINE = re.compile(r"^\s*(?:--+\s*)?([A-Za-z_]\w*)\s*=\s*nil\s*(?:,|$|--)")
OPENED = re.compile(r"^\s*(?:--+\s*)?([A-Za-z_]\w*)\s*=\s*\{")


def split_type(text):
    """`(members, description)` of a field's `type description` text."""
    text = text.strip()
    members, pos = [], 0
    while True:
        m = reference.MEMBER.match(text, pos)
        if not m:
            break
        members.append(m.group(0))
        pos = m.end()
        c = reference.CONTINUE.match(text, pos)
        if not c:
            break
        pos = c.end()
    return members, text[pos:].lstrip(" #").strip()


def read_classes(files):
    """`{class: (parents, {field: (optional, type text, description)})}` of the LuaLS annotations."""
    classes = {}
    for path in files:
        try:
            lines = Path(path).read_text(encoding="utf-8", errors="replace").split("\n")
        except OSError:
            continue
        current = None
        for line in lines:
            m = CLASS.match(line)
            if m:
                parents = [p.strip() for p in (m.group(2) or "").split(",") if p.strip()]
                current = classes.setdefault(m.group(1), (parents, {}))
                continue
            m = FIELD.match(line)
            if m and current:
                members, desc = split_type(m.group(3))
                optional = m.group(2) == "?" or any(x == "nil" or x.endswith("?") for x in members)
                current[1].setdefault(m.group(1), (optional, "|".join(members), desc))
                continue
            if line.strip() and not line.strip().startswith("--"):
                current = None
    return classes


def fields_of(name, classes, seen=()):
    """The fields of a class with those it inherits."""
    if name not in classes or name in seen:
        return {}
    parents, own = classes[name]
    out = {}
    for parent in parents:
        out.update(fields_of(parent, classes, (*seen, name)))
    out.update(own)
    return out


def defaults_file(repo):
    found = sorted(Path(repo).glob("lua/*/config/DEFAULTS.lua"))
    return found[0] if found else None


def root_class(text, classes):
    """The class named by the annotation above the DEFAULTS table."""
    name = None
    for line in text.split("\n"):
        m = ROOT.match(line)
        if m:
            name = m.group(1)
        elif TABLE_START.match(line) and name in classes:
            return name
    return None


def nil_lines(text):
    """The paths that DEFAULTS.lua spells out as `key = nil`, active or commented."""
    paths, stack = [], []
    for line in text.split("\n"):
        m = NIL_LINE.match(line)
        if m:
            path = ".".join([*(k for k in stack[1:] if k), m.group(1)])
            if path not in paths:
                paths.append(path)
        code = "" if line.lstrip().startswith("--") else line
        code = re.sub(r'"[^"]*"|\'[^\']*\'', '""', code)
        code = re.sub(r"--.*$", "", code)
        opens, closes = code.count("{"), code.count("}")
        if opens > closes:
            opened = OPENED.match(code)
            stack.extend([opened.group(1) if opened else None] + [None] * (opens - closes - 1))
        elif closes > opens:
            del stack[max(0, len(stack) - (closes - opens)) :]
    return paths


def typed_options(repo):
    """`{path: (optional, type text, description)}` of every field reachable from the DEFAULTS' config class."""
    path = defaults_file(repo)
    if path is None:
        return {}
    classes = read_classes(reference.lua_files(repo))
    root = root_class(path.read_text(encoding="utf-8", errors="replace"), classes)
    out = {}

    def walk(name, prefix, seen):
        for field, info in fields_of(name, classes).items():
            dotted = f"{prefix}.{field}" if prefix else field
            out[dotted] = info
            nested = [t.rstrip("?") for t in info[1].split("|") if t.rstrip("?") in classes]
            if len(nested) == 1 and nested[0] not in seen:
                walk(nested[0], dotted, (*seen, nested[0]))

    if root:
        walk(root, "", (root,))
    return out


def nil_rows(repo, rows, typed=None):
    """`path<TAB>nil<TAB>nil` rows of the options without a default that `rows` (the loaded DEFAULTS) do not hold."""
    path = defaults_file(repo)
    if path is None:
        return []
    typed = typed_options(repo) if typed is None else typed
    known = {r.split("\t")[0]: (r.split("\t") + ["", ""])[1] for r in rows}
    found = nil_lines(path.read_text(encoding="utf-8", errors="replace"))
    for dotted, (optional, _type, _desc) in typed.items():
        if not optional or dotted in found or dotted.split(".")[-1].startswith("_"):
            continue
        parent = dotted.rpartition(".")[0]
        # Under a table DEFAULTS does not spell out (nil or a leaf) the fields are that option's business.
        if not parent or (known.get(parent) == "table"):
            found.append(dotted)
    return [f"{p}\tnil\tnil" for p in found if p not in known]


def paste_line(path, rows, typed, values=()):
    """The commented line for a spec that names `path`: default, allowed values, description."""
    key = path.split(".")[-1]
    row = next((r.split("\t") for r in rows if r.split("\t")[0] == path), [path, "nil", "nil"])
    kind = row[1] if len(row) > 1 else "nil"
    default = "{}" if kind == "table" else (row[2] if len(row) > 2 else "nil")
    _optional, type_text, desc = typed.get(path, (False, "", ""))
    notes = []
    if values:
        notes.append(" | ".join(f'"{v}"' for v in values))
    elif kind == "nil" and type_text:
        notes.append(type_text)
    if desc:
        notes.append(desc)
    note = "  ".join(notes)
    return f"-- {key} = {default}," + (f" -- {note}" if note else "")
