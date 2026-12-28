#!/usr/bin/env bash
# Keeps a repository's copy of the shared harness skill equal to the copy in lifekit-hq/.github at a
# release tag. The copy is two paths, nothing else: the skill folder under .agents/skills and the
# link under .claude/skills that hand-opened Claude Code sessions read.
#
#   standard/harness-sync.sh check <source-root> <target-root>
#   standard/harness-sync.sh sync  <source-root> <target-root>
#
# check prints one "path: reason" line per difference and exits 1 when there is any.
# sync writes the copy, commits it on one branch of the target and opens or updates one pull request.
# Environment for sync: REF (the release tag the copy comes from), BASE (the pull request's base
# branch, default main), BRANCH (default harness-sync/<skill>), GH_TOKEN for gh and git's push.
#
# AndreasAugustin/actions-template-sync was checked and not used: to limit it to one folder every
# repository would carry its own ignore file, and a file the copy drops stays unless its non-default
# force-deletion option is set. repo-file-sync-action needs a central config that writes to every
# repository, which breaks the consumer-pulls rule. peter-evans/create-pull-request would replace only
# the branch and pull request half below.
set -euo pipefail

skills=(fix-a-defect)
mode=${1:?usage: harness-sync.sh check|sync <source-root> <target-root>}
src=$(cd "${2:?source root}" && pwd)
dst=$(cd "${3:?target root}" && pwd)

link_target() { printf '../../.agents/skills/%s' "$1"; }

differences() {
  local skill=$1 file
  if [[ ! -d "$src/.agents/skills/$skill" ]]; then
    echo "the pinned tag has no .agents/skills/$skill"
    return
  fi
  if [[ ! -d "$dst/.agents/skills/$skill" ]]; then
    echo ".agents/skills/$skill: missing"
  else
    while IFS= read -r file; do
      echo ".agents/skills/$skill/$file: differs from the pinned tag"
    done < <(diff -rq "$src/.agents/skills/$skill" "$dst/.agents/skills/$skill" 2>/dev/null |
      sed -E "s#^Files .*/\.agents/skills/$skill/([^ ]+) and .* differ\$#\1#; s#^Only in .*/\.agents/skills/$skill/?([^:]*): (.*)\$#\1/\2#; s#^Only in .*/\.agents/skills/$skill: (.*)\$#\1#; s#^/##")
  fi
  if [[ "$(readlink "$dst/.claude/skills/$skill" 2>/dev/null || true)" != "$(link_target "$skill")" ]]; then
    echo ".claude/skills/$skill: not a link to $(link_target "$skill")"
  fi
}

check() {
  local skill out bad=0
  for skill in "${skills[@]}"; do
    out=$(differences "$skill" | LC_ALL=C sort)
    if [[ -n "$out" ]]; then echo "$out"; bad=1; fi
  done
  return "$bad"
}

write_copy() {
  local skill
  for skill in "${skills[@]}"; do
    rm -rf "${dst:?}/.agents/skills/$skill" "${dst:?}/.claude/skills/$skill"
    mkdir -p "$dst/.agents/skills" "$dst/.claude/skills"
    cp -R "$src/.agents/skills/$skill" "$dst/.agents/skills/$skill"
    ln -s "$(link_target "$skill")" "$dst/.claude/skills/$skill"
  done
}

sync() {
  local ref=${REF:?REF is the release tag the copy comes from} base=${BASE:-main} skill paths=() open
  for skill in "${skills[@]}"; do
    paths+=(".agents/skills/$skill" ".claude/skills/$skill")
  done
  cd "$dst"
  # The copy is written on the base branch's tree, so a current copy leaves nothing to commit.
  # -f: a repository may ignore these paths (lifekit-stack ignores /.claude/skills); git add refuses
  # an ignored path without it, and git status does not list one, so the staged diff decides.
  write_copy
  git add -f -A -- "${paths[@]}"
  if git diff --cached --quiet -- "${paths[@]}"; then
    echo "harness copy is current at $ref"
    return 0
  fi
  local branch=${BRANCH:-harness-sync/${skills[0]}}
  git checkout -q -B "$branch"
  git commit -q -m "chore(harness): sync ${skills[*]} at $ref"
  # The branch holds only this sync, so a newer tag replaces the open pull request's commit.
  git push -q --force origin "$branch"
  local title="chore(harness): sync ${skills[*]} at $ref"
  local body="Copies the shared harness skill (${skills[*]}) from lifekit-hq/.github at $ref into this repository, and links it for Claude Code. Nothing else changes. The next weekly run replaces this pull request's commit if a newer tag has a different copy."
  open=$(gh pr list --head "$branch" --state open --json number --jq '.[0].number // empty')
  if [[ -n "$open" ]]; then
    gh pr edit "$open" --title "$title" --body "$body"
  else
    gh pr create --base "$base" --head "$branch" --title "$title" --body "$body"
  fi
}

case "$mode" in
  check) check ;;
  sync) sync ;;
  *) echo "unknown mode: $mode" >&2; exit 2 ;;
esac
