#!/usr/bin/env bash
# install.sh -- install the git hooks of this directory into one or more repos.
#
#   bash scripts/git-hooks/install.sh [--commit-msg-only|--pre-commit-only|--manual-push-only] <repo> [<repo> ...]
#
# Installs two hooks, each as a one-liner that calls the script from this checkout
# (later changes to the scripts need no reinstall):
#   pre-commit  -> pre-commit-large-files.sh        (marker: large-files-hook)
#                  the one copy lives in gitsuite.nvim (scripts/hooks/), found through $GITSUITE_NVIM_DIR,
#                  or $REPOS_DIR/gitsuite.nvim
#   commit-msg  -> commit-msg-no-claude-trailer.sh  (marker: no-claude-trailer-hook)
# --commit-msg-only installs just the commit-msg hook, --pre-commit-only just the pre-commit hook.
# --manual-push-only installs just the pre-push hook of repos that are pushed only by
# hand, after a confirmation (WKDBook-Tricentis, tricentis-vault):
#   pre-push    -> pre-push-manual-only.sh          (marker: manual-push-hook)
# An existing hook that is not ours is left alone (reported, exit 1).
#
# The commit-msg hook overlaps with the global commit-msg of tasks-vault/TOOLS/git-global-hooks.md (GIT-02) and is kept on
# purpose: it is the fallback for a clone or a machine without the global hooks (no setup-claude-code yet, a cloud
# checkout, the workstation). Where both run, the second finds nothing left to strip.

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
status=0
only_commit_msg=0
only_pre_commit=0
only_manual_push=0
if [ "$1" = "--commit-msg-only" ]; then
  only_commit_msg=1
  shift
elif [ "$1" = "--pre-commit-only" ]; then
  only_pre_commit=1
  shift
elif [ "$1" = "--manual-push-only" ]; then
  only_manual_push=1
  shift
fi

# The large-files script of gitsuite.nvim (its single source), as an absolute path; fails when gitsuite.nvim is not there.
large_files_script() {
  local dir
  for dir in "${GITSUITE_NVIM_DIR:-}" "${REPOS_DIR:+$REPOS_DIR/gitsuite.nvim}"; do
    if [ -n "$dir" ] && [ -f "$dir/scripts/hooks/pre-commit-large-files.sh" ]; then
      (cd "$dir/scripts/hooks" && printf '%s/pre-commit-large-files.sh' "$(pwd)")
      return 0
    fi
  done
  return 1
}

# install_hook <hooks-dir> <hook-name> <script> <marker>
install_hook() {
  local target="$1/$2"
  if [ -f "$target" ] && ! grep -q "$4" "$target"; then
    echo "skip: $target exists and is not ours" >&2
    status=1
    return
  fi
  printf '#!/usr/bin/env bash\n%s\nexec bash "%s" "$@"\n' "$4" "$3" >"$target"
  chmod +x "$target"
  echo "installed: $target"
}

for repo in "$@"; do
  # The repository's own hooks folder, not `--git-path hooks`: that follows core.hooksPath, which the
  # global hooks of setup-claude-code.ps1 point at a folder shared by every repo (and whose scripts only hand
  # over to <git-common-dir>/hooks/<name>). Installing there would hit all repos, or be skipped as foreign.
  common="$(git -C "$repo" rev-parse --git-common-dir 2>/dev/null)" || {
    echo "skip: $repo is not a git repository" >&2
    status=1
    continue
  }
  hooks="$common/hooks"
  case "$hooks" in /* | [A-Za-z]:*) ;; *) hooks="$repo/$hooks" ;; esac
  mkdir -p "$hooks"
  if [ "$only_manual_push" -eq 1 ]; then
    install_hook "$hooks" pre-push "$here/pre-push-manual-only.sh" "# manual-push-hook"
    continue
  fi
  if [ "$only_commit_msg" -eq 0 ]; then
    if large_files="$(large_files_script)"; then
      install_hook "$hooks" pre-commit "$large_files" "# large-files-hook"
    else
      echo "skip: pre-commit for $repo: gitsuite.nvim not found (set GITSUITE_NVIM_DIR or clone it to \$REPOS_DIR/gitsuite.nvim)" >&2
      status=1
    fi
  fi
  [ "$only_pre_commit" -eq 1 ] && continue
  install_hook "$hooks" commit-msg "$here/commit-msg-no-claude-trailer.sh" "# no-claude-trailer-hook"
done

exit $status
