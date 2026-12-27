#!/usr/bin/env bash
# Richtet Claude Code auf dieser Maschine (Linux/macOS) gemaess der in
# diesem Ordner versionierten Vorlagen ein (Env-Vars, ~/.claude/CLAUDE.md,
# ~/.claude/settings.json). Idempotent - nach jedem Pull erneut ausfuehrbar.
# Windows-Pendant: setup-claude-code.ps1
#
# Usage: ./setup-claude-code.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# CDX -> NOTES -> docs -> nvim-config-root. Always derived from this script's location, never taken
# from the environment (an inherited NVIM_CONFIG_DIR may point at another checkout).
NVIM_CONFIG_DIR="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CLAUDE_DIR="$HOME/.claude"

echo "NVIM_CONFIG_DIR = $NVIM_CONFIG_DIR"

# --- 1. Env-Variablen -------------------------------------------------------

echo
echo "[1/3] Env-Variablen"

mkdir -p "$CLAUDE_DIR"
ENV_FILE="$CLAUDE_DIR/env.sh"

REPOS_DIR_VALUE="${REPOS_DIR:-}"
if [ -z "$REPOS_DIR_VALUE" ] && [ -f "$ENV_FILE" ]; then
  REPOS_DIR_VALUE="$(sed -n 's/^export REPOS_DIR="\(.*\)"$/\1/p' "$ENV_FILE" | tail -1)"
fi
if [ -z "$REPOS_DIR_VALUE" ]; then
  while true; do
    read -r -p "  REPOS_DIR ist auf dieser Maschine nicht gesetzt. Pfad zur Repos-Wurzel eingeben (z.B. /home/user/repos): " REPOS_DIR_VALUE
    if [ -n "$REPOS_DIR_VALUE" ] && [ -d "$REPOS_DIR_VALUE" ]; then
      break
    fi
    echo "  Pfad '$REPOS_DIR_VALUE' existiert nicht - bitte erneut eingeben."
  done
  echo "  REPOS_DIR gesetzt: $REPOS_DIR_VALUE"
else
  echo "  REPOS_DIR bereits gesetzt: $REPOS_DIR_VALUE"
fi

# A variable the setup keeps once it is set: this shell first, then the env file of the last run.
known_value() {
  local value="${!1:-}"
  if [ -z "$value" ] && [ -f "$ENV_FILE" ]; then
    value="$(sed -n "s/^export $1=\"\(.*\)\"$/\1/p" "$ENV_FILE" | tail -1)"
  fi
  printf '%s' "$value"
}

# TESTING_SNAPSHOT_DIR is not set here: on Linux/macOS testing.nvim keeps its snapshots below the state directory,
# which lives with the home directory. setup-claude-code.ps1 sets it on Windows, where the default %TEMP% sits on the
# often small system drive (tasks-vault ALL/platte-c-laeuft-voll-...). Set it by hand if the home disk is small.
# TESTING_TRUST_ROOTS: testing.nvim runs a project's .testing.lua only once it is trusted. Without it local runs end
# with exit 2, and so does the pre-push gate of tasks-vault below, for every push. A list that is set stays.
TRUST_ROOTS_VALUE="$(known_value TESTING_TRUST_ROOTS)"
TRUST_ROOTS_VALUE="${TRUST_ROOTS_VALUE:-$REPOS_DIR_VALUE}"

# RULES_VAULT, TASKS_VAULT: roots of the repos of the same name, as in setup-claude-code.ps1. Every session loads the
# context documents of rules-vault (step [rules] below), so it is cloned or fast-forwarded here first; foreign changes
# or another branch only warn (rules-vault.js ensure, git only).
RULES_VAULT_VALUE="$(known_value RULES_VAULT)"
RULES_VAULT_JS="$SCRIPT_DIR/rules-vault.js"
if command -v node > /dev/null 2>&1; then
  node "$RULES_VAULT_JS" ensure "${RULES_VAULT_VALUE:-$REPOS_DIR_VALUE/rules-vault}" || true
else
  echo "  node fehlt: rules-vault nicht geklont/aktualisiert."
fi
if [ -z "$RULES_VAULT_VALUE" ] && [ -d "$REPOS_DIR_VALUE/rules-vault" ]; then
  RULES_VAULT_VALUE="$REPOS_DIR_VALUE/rules-vault"
fi
TASKS_VAULT_VALUE="$(known_value TASKS_VAULT)"
if [ -z "$TASKS_VAULT_VALUE" ] && [ -d "$REPOS_DIR_VALUE/tasks-vault" ]; then
  TASKS_VAULT_VALUE="$REPOS_DIR_VALUE/tasks-vault"
fi

cat > "$ENV_FILE" <<EOF
# Generiert von setup-claude-code.sh - nicht von Hand editieren.
export NVIM_CONFIG_DIR="$NVIM_CONFIG_DIR"
# Alter Name, fuer aeltere Skripte/Notizen weiter gesetzt.
export NVIM_CONFIG="$NVIM_CONFIG_DIR"
export REPOS_DIR="$REPOS_DIR_VALUE"
export TESTING_TRUST_ROOTS="$TRUST_ROOTS_VALUE"
EOF
if [ -n "$RULES_VAULT_VALUE" ]; then
  echo "export RULES_VAULT=\"$RULES_VAULT_VALUE\"" >> "$ENV_FILE"
else
  echo "  RULES_VAULT nicht gesetzt und $REPOS_DIR_VALUE/rules-vault fehlt: Repo rules-vault klonen, dann das Skript erneut ausfuehren."
fi
if [ -n "$TASKS_VAULT_VALUE" ]; then
  echo "export TASKS_VAULT=\"$TASKS_VAULT_VALUE\"" >> "$ENV_FILE"
else
  echo "  TASKS_VAULT nicht gesetzt und $REPOS_DIR_VALUE/tasks-vault fehlt: Repo tasks-vault klonen, dann das Skript erneut ausfuehren."
fi
echo "  $ENV_FILE geschrieben."

# NVIM_MACHINE_ROLE (workstation | nicht gesetzt = privater Rechner) wird hier nicht gesetzt, nur angezeigt:
# lua/machine.lua der nvim-Config und die Claude-Regeln lesen sie. Gleiche Auswertung wie machine.lua (lower()).
MACHINE_ROLE="$(printf '%s' "${NVIM_MACHINE_ROLE:-}" | tr '[:upper:]' '[:lower:]')"
case "$MACHINE_ROLE" in
  workstation) echo "  Maschine: workstation (NVIM_MACHINE_ROLE)" ;;
  "") echo "  Maschine: privater Rechner (NVIM_MACHINE_ROLE nicht gesetzt)" ;;
  default) echo "  Maschine: privater Rechner (NVIM_MACHINE_ROLE=default)" ;;
  *) echo "  Maschine: unbekannte NVIM_MACHINE_ROLE '$NVIM_MACHINE_ROLE' - nvim und die Skripte sperren wie auf der Workstation; Tippfehler?" ;;
esac

SOURCE_LINE="[ -f \"$ENV_FILE\" ] && . \"$ENV_FILE\""
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
  if [ -f "$rc" ]; then
    if ! grep -qF "$ENV_FILE" "$rc"; then
      printf '\n# Claude Code env (siehe %s)\n%s\n' "$ENV_FILE" "$SOURCE_LINE" >> "$rc"
      echo "  Sourcing-Zeile ergaenzt in $rc"
    else
      echo "  $rc sourced $ENV_FILE bereits."
    fi
  fi
done

echo "  Hinweis: neue Shell starten (oder 'source $ENV_FILE'), damit die Env-Vars gelten."

# --- 2. ~/.claude/CLAUDE.md (Symlink, Fallback Kopie) -----------------------

echo
echo "[2/3] CLAUDE.md"

CLAUDE_MD_SOURCE="$SCRIPT_DIR/CLAUDE.global.md"
CLAUDE_MD_TARGET="$CLAUDE_DIR/CLAUDE.md"

if [ -L "$CLAUDE_MD_TARGET" ] && [ "$(readlink "$CLAUDE_MD_TARGET")" = "$CLAUDE_MD_SOURCE" ]; then
  echo "  Symlink bereits korrekt."
else
  if [ -e "$CLAUDE_MD_TARGET" ] || [ -L "$CLAUDE_MD_TARGET" ]; then
    backup="$CLAUDE_MD_TARGET.bak-$(date +%Y%m%d-%H%M%S%N)"
    mv "$CLAUDE_MD_TARGET" "$backup"
    echo "  Bestehende CLAUDE.md gesichert nach: $backup"
  fi
  ln -s "$CLAUDE_MD_SOURCE" "$CLAUDE_MD_TARGET"
  echo "  Symlink angelegt: $CLAUDE_MD_TARGET -> $CLAUDE_MD_SOURCE"
fi

# --- 3. ~/.claude/settings.json (Merge, via gemeinsames Node-Skript) --------

echo
echo "[3/3] settings.json"

if ! command -v node > /dev/null 2>&1; then
  echo "  FEHLER: node nicht gefunden. Wird sowohl fuer den Merge als auch fuer" >&2
  echo "  check-lua-hook.js gebraucht - bitte Node.js installieren und Skript erneut ausfuehren." >&2
  exit 1
fi

node "$SCRIPT_DIR/merge-claude-settings.js" \
  "$SCRIPT_DIR/settings.global.json" \
  "$CLAUDE_DIR/settings.json" \
  "$NVIM_CONFIG_DIR"

# ~/.claude/rules: context documents of rules-vault, as in setup-claude-code.ps1. Claude Code loads
# ~/.claude/rules/*.md at the start of every session without an approval dialog; foreign files there stay untouched.
echo
echo "[rules] ~/.claude/rules aus dem rules-vault"
LINK_FLAGS=()
if [ "$MACHINE_ROLE" = "workstation" ]; then LINK_FLAGS+=(--workstation); fi
node "$RULES_VAULT_JS" link "${RULES_VAULT_VALUE:--}" "$CLAUDE_DIR" ${LINK_FLAGS[@]+"${LINK_FLAGS[@]}"} \
  || echo "  Kontext-Dokumente nicht verlinkt, siehe Ausgabe oben."

# LuaLS config for the repos root: sessions with cwd = $REPOS_DIR start one
# lua-language-server (plugin lua-lsp) over the whole repos tree. Same as in
# setup-claude-code.ps1.
echo
echo "[luals] .luarc.jsonc fuer die Repos-Wurzel"
bash "$SCRIPT_DIR/install-repos-luarc.sh" "$REPOS_DIR_VALUE"

echo
echo "[git] Globale Hooks"
HOOK_SRC="${REPOS_DIR_VALUE:+$REPOS_DIR_VALUE/tasks-vault/TOOLS/scripts/git-global-hooks}"
HOOK_DST="$HOME/.config/git/global-hooks"
if [ -z "$HOOK_SRC" ] || [ ! -d "$HOOK_SRC" ]; then
  echo "  Quelle fehlt (${HOOK_SRC:-REPOS_DIR unbekannt}): Repo tasks-vault klonen, dann das Skript erneut ausfuehren."
else
  mkdir -p "$HOOK_DST"
  cp "$HOOK_SRC"/* "$HOOK_DST/"
  chmod +x "$HOOK_DST"/*
  CURRENT_HOOKS="$(git config --global --get core.hooksPath || true)"
  if [ -z "$CURRENT_HOOKS" ]; then
    git config --global core.hooksPath "$HOOK_DST"
    echo "  core.hooksPath gesetzt: $HOOK_DST"
  elif [ "$CURRENT_HOOKS" = "$HOOK_DST" ]; then
    echo "  core.hooksPath bereits gesetzt."
  else
    echo "  core.hooksPath zeigt auf '$CURRENT_HOOKS' (fremd): nicht ueberschrieben."
  fi
  echo "  Hinweis: History-Rewrites brauchen ALLOW_FORCE_PUSH=1 (TOOLS/history-rewrite-runbook.md)."
fi

# merge=ours in .gitattributes (generated docs/map): git knows the driver only when it is configured per machine.
# Without it, pull --rebase --autostash conflicts as soon as a session has regenerated the map.
git config --global merge.ours.driver true
echo "  merge.ours.driver gesetzt."

# The pre-push of the vault lives in .git/hooks (not versioned, the global hook calls it): it checks the pushed commit
# on a snapshot, not the shared working tree. Profile push (gate-own): only the areas the push changes count. On every
# machine: on the workstation the hook itself runs only the land guard (NVIM_MACHINE_ROLE). --auto-trust (releasing the
# pushed commits for the runner guard) is Stefan's, given once per clone by hand: the script keeps it only when the
# installed hook has it (trust_pushed), never grants it and never takes it back. Same step as in setup-claude-code.ps1.
# A failure here only warns, under `set -e` too.
echo
echo "[git] pre-push-Gate von tasks-vault"
VAULT_ROOT="${REPOS_DIR_VALUE:+$REPOS_DIR_VALUE/tasks-vault}"
TESTING_DRIVER="${REPOS_DIR_VALUE:+$REPOS_DIR_VALUE/testing.nvim/scripts/testing.lua}"
HOOK_ARGS=(--run=push --verify=fast --snapshot)
if [ -n "$VAULT_ROOT" ] && [ -d "$VAULT_ROOT" ]; then
  # the repository's own hook (<git-common-dir>/hooks/pre-push): a global core.hooksPath hook only hands over to it
  VAULT_COMMON="$(git -C "$VAULT_ROOT" rev-parse --git-common-dir 2> /dev/null || true)"
  # relative to the vault (".git") unless git says otherwise; no --path-format, that needs git 2.31
  case "$VAULT_COMMON" in
    "" | /* | [A-Za-z]:*) ;;
    *) VAULT_COMMON="$VAULT_ROOT/$VAULT_COMMON" ;;
  esac
  if [ -n "$VAULT_COMMON" ] && [ -f "$VAULT_COMMON/hooks/pre-push" ] \
    && [[ "$(cat "$VAULT_COMMON/hooks/pre-push")" == *trust_pushed* ]]; then
    HOOK_ARGS+=(--auto-trust)
    echo "  --auto-trust bleibt (im installierten Hook freigegeben)."
  fi
fi
if [ -z "$VAULT_ROOT" ] || [ ! -d "$VAULT_ROOT" ] || [ ! -f "$TESTING_DRIVER" ]; then
  echo "  tasks-vault oder testing.nvim fehlt unter '$REPOS_DIR_VALUE': klonen, dann das Skript erneut ausfuehren."
elif ! command -v nvim > /dev/null 2>&1; then
  echo "  nvim nicht auf dem PATH: Hook nicht installiert."
elif ! nvim -n -i NONE --headless -u NONE -l "$TESTING_DRIVER" ci hook install "${HOOK_ARGS[@]}" "--root=$VAULT_ROOT"; then
  echo "  Hook nicht installiert, siehe Ausgabe oben."
fi

# The merge driver tasks-index (tasks.nvim, vault_merge.lua): ROADMAP/TASKS.md is generated, a conflict in it is none.
# The driver lives in the git config of the vault clone (per machine), the .gitattributes lines are committed in the
# vault. Only when the vault's HEAD has them: else `install` writes them uncommitted into the shared working tree.
# Idempotent (rewrites only the config); on every machine, the workstation too. Same step as in setup-claude-code.ps1.
echo
echo "[git] Merge-Treiber von tasks-vault (tasks-index)"
TASKS_DRIVER="${REPOS_DIR_VALUE:+$REPOS_DIR_VALUE/tasks.nvim/scripts/tasks.lua}"
# into a variable, not `| grep -q`: under pipefail an early grep exit can fail git with SIGPIPE
VAULT_ATTRS=""
if [ -n "$VAULT_ROOT" ] && [ -e "$VAULT_ROOT/.git" ]; then
  VAULT_ATTRS="$(git -C "$VAULT_ROOT" show HEAD:.gitattributes 2> /dev/null || true)"
fi
if [ -z "$VAULT_ROOT" ] || [ ! -e "$VAULT_ROOT/.git" ] || [ -z "$TASKS_DRIVER" ] || [ ! -f "$TASKS_DRIVER" ]; then
  echo "  tasks-vault oder tasks.nvim fehlt unter '$REPOS_DIR_VALUE': uebersprungen (klonen, dann das Skript erneut ausfuehren)."
elif ! command -v nvim > /dev/null 2>&1; then
  echo "  nvim nicht auf dem PATH: Treiber nicht installiert."
elif [[ "$VAULT_ATTRS" != *"merge=tasks-index"* ]]; then
  echo "  .gitattributes im HEAD von tasks-vault ohne merge=tasks-index: Vault pullen, dann das Skript erneut ausfuehren."
elif ! nvim -n -i NONE --headless -u NONE -l "$TASKS_DRIVER" merge-driver install "--vault=$VAULT_ROOT"; then
  echo "  Treiber nicht installiert, siehe Ausgabe oben."
fi

# The versioned skills (skills/<name>/SKILL.md): one link ~/.claude/skills/<name> each (copy when no link is possible,
# then run this script again after a change). A foreign folder of the same name is moved aside, never overwritten.
# Same step as in the .ps1.
echo
echo "[skills] ~/.claude/skills aus skills/"
mkdir -p "$HOME/.claude/skills"
for skill_dir in "$SCRIPT_DIR"/skills/*/; do
  [ -f "${skill_dir}SKILL.md" ] || continue
  skill_dir="${skill_dir%/}"
  skill_name="$(basename "$skill_dir")"
  dest="$HOME/.claude/skills/$skill_name"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$skill_dir" ]; then
    echo "  $skill_name: Symlink bereits korrekt."
    continue
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    if [ ! -L "$dest" ] && [ "$(find "$dest" -type f | wc -l)" -eq 1 ] && cmp -s "$dest/SKILL.md" "$skill_dir/SKILL.md"; then
      rm -rf "$dest"
    else
      backup="$dest.bak-$(date +%Y%m%d-%H%M%S)"
      mv "$dest" "$backup"
      echo "  $skill_name: Bestehenden Skill gesichert nach: $backup"
    fi
  fi
  if ln -s "$skill_dir" "$dest" 2> /dev/null; then
    echo "  $skill_name: Symlink angelegt."
  else
    cp -R "$skill_dir" "$dest"
    echo "  $skill_name: kein Symlink moeglich - kopiert."
  fi
done

# The vault hooks (tasks.nvim, `tasks hook install`): pre-commit refuses a commit whose staged TASKS.md is stale;
# pre-rebase refuses a rebase in the shared main clone (not in a worktree) with a pointer to `tasks push`; post-merge
# warns after a fast-forward pull. Sets pull.rebase=true in the vault clone. Never overwrites another hook of the same
# name; the global hooks (core.hooksPath) hand over to these. Idempotent; on every machine. Same step as in the .ps1.
echo
echo "[git] Vault-Hooks von tasks-vault (pre-commit, pre-rebase, post-merge)"
if [ -z "$VAULT_ROOT" ] || [ ! -e "$VAULT_ROOT/.git" ] || [ -z "$TASKS_DRIVER" ] || [ ! -f "$TASKS_DRIVER" ]; then
  echo "  tasks-vault oder tasks.nvim fehlt unter '$REPOS_DIR_VALUE': uebersprungen (klonen, dann das Skript erneut ausfuehren)."
elif ! command -v nvim > /dev/null 2>&1; then
  echo "  nvim nicht auf dem PATH: Hooks nicht installiert."
else
  nvim -n -i NONE --headless -u NONE -l "$TASKS_DRIVER" hook install "--vault=$VAULT_ROOT" > /dev/null || true
  # status prints one line per hook and exits 1 unless all three are installed and a pull rebases
  if ! nvim -n -i NONE --headless -u NONE -l "$TASKS_DRIVER" hook status "--vault=$VAULT_ROOT"; then
    echo "  Hooks nicht vollstaendig: ein fremder Hook gleichen Namens? Siehe Ausgabe oben."
  fi
  # `git tp` in the vault clone = `tasks push --attempts=5` (git cannot rename `push` itself); the full path, because
  # `tasks` is not on the PATH everywhere. Git appends the arguments (`git tp HEAD`). Same as in the .ps1.
  TASKS_BIN="${TASKS_DRIVER%/scripts/tasks.lua}/bin/tasks"
  if git -C "$VAULT_ROOT" config --local alias.tp "!'$TASKS_BIN' push --attempts=5"; then
    echo "  git tp = tasks push --attempts=5"
  else
    echo "  Alias git tp nicht gesetzt."
  fi
fi

echo
echo "[git] Commit-Signatur (Geraete-Registry fuer den runner-guard von testing.nvim)"
bash "$SCRIPT_DIR/setup-git-signing.sh" || echo "  Signatur nicht eingerichtet (siehe oben)."

echo
INSTALL_TOOLS="$SCRIPT_DIR/../../../scripts/install-tools/install-tools.sh"
echo "[optional] Dev-Toolchains (nvim/cpp/rust/web/tauri) installieren?"
if [ "$(printf '%s' "${NVIM_MACHINE_ROLE:-}" | tr '[:upper:]' '[:lower:]')" = "workstation" ]; then
  # install-tools itself leaves out the ai family's tools there; build toolchains are allowed
  echo "  Workstation: Bau-Toolchains ja; die Tools der ai-Familie werden hier ausgelassen."
fi
echo "  Was auf dieser Maschine schon da ist:"
bash "$INSTALL_TOOLS" --status || true
read -r -p "  Profile kommagetrennt (nvim,cpp,rust,web,tauri), all = alle, leer = ueberspringen: " PROFILES
if [ -n "$PROFILES" ]; then
  bash "$INSTALL_TOOLS" --profile "$PROFILES" || true
fi
echo "  Die CLI-Tools der Plugins (lazygit, pandoc, poppler, ...) bringt nach dem Klonen der Repos:"
echo "  bash \"$INSTALL_TOOLS\" --list   (dann ohne --list zum Installieren)"

echo
echo "Fertig."
