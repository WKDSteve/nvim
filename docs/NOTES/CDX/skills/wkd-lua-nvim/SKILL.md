---
name: wkd-lua-nvim
description: Use when writing, reviewing, or starting Lua/Neovim code (plugins, config, lib.nvim usage), when a LuaLS diagnostic appears, or before merge/release of a .nvim repo. Routes to the canonical rules in $RULES_VAULT/rulesets/lua instead of restating them.
---

# Lua / Neovim rules (router)

The rules live in `$RULES_VAULT/rulesets/lua` (canonical, no copies). This skill
only decides WHICH file to read WHEN. Never restate or paraphrase rules here.

If `$RULES_VAULT` is unset: clone `rules-vault` into `$REPOS_DIR` and re-run
`setup-claude-code.ps1`.

## Core rule

- `regeln/` is read WHILE writing code.
- `gates/` is ticked at ONE point in time (project start, before merge, before release).
- `belege/` is consulted only when a rule is unclear or doubtful.
Do not open `gates/REVIEW.md` while writing, and do not open `regeln/` only before merge.

## Pick the entry point

| Situation | Read |
| --------- | ---- |
| New plugin/repo | `gates/NEW_PROJECT.md` completely (NEW-01..NEW-57) before the first line of code, then `regeln/PRINCIPLES.md` §1 |
| Feature / bugfix | the matching section of `regeln/LUA_NVIM.md` (by topic, never the whole file); `regeln/PRINCIPLES.md` only if module structure is in question |
| A concrete LuaLS warning | `luals/DIAGNOSEN.md` (code -> likely cause -> fix), not the rule table |
| Hotpath / performance | `regeln/PERFORMANCE.md`, start at "Reihenfolge des Vorgehens"; no optimization without a before/after measurement |
| Comments, drift cleanup | `kommentare/MUSTER.md` |
| Before merge | `gates/REVIEW.md` |
| Before release | `gates/RELEASE.md` |
| A rule seems wrong or unclear | `belege/`, then `nachschlagen/` |

## Topic -> section in regeln/LUA_NVIM.md

lib.nvim use (LUA-01..03) · error handling (ERR-*) · vim.api safety (LUA-10..17) ·
third-party plugins/lazy-loading/autocmds (LUA-90..96) · Treesitter (TS-*) ·
cross-platform (XP-01..07) · security (SEC-*) · buffers/windows (UI-50..56) ·
UI/keymaps (UI-01..44) · state/metatables (LUA-30..47) · annotations (LUA-60..66) ·
LuaLS diagnostics (LLS-01..46) · configurability (LUA-80..87, LUA-98).

## Working rules

- Read only the section for the current task; cite rule IDs (e.g. `LUA-12`) in reviews.
- A cluster of similar findings is usually one root cause or a wrong measurement base, not many bugs.
- Tick gate items with a note when they do not apply; never silently skip them.
- Do not duplicate rule text into the repo's `CLAUDE.md`; link to the vault instead.
