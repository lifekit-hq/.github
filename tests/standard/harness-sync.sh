#!/usr/bin/env bash
# Self-test for standard/harness-sync.sh on scratch git repositories.
#
# Intent (the task's goal, from the plan on LIHG-88): a kept repository receives one pull request with
# the shared skill's copy at the pinned tag, and a stale copy is named. The source is this repository's
# own skill, the target a repository shaped like a kept one with a bare origin; gh is a stand-in that
# records its calls, since the pull request itself is GitHub's.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
sync="$here/../../standard/harness-sync.sh"
source_root=$(cd "$here/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0

ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }
expect() { # <name> <expected> <actual>
  if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1: expected '$2', got '$3'"; fi
}

mkdir "$work/bin"
cat >"$work/bin/gh" <<'GH'
#!/usr/bin/env bash
echo "$*" >>"$GH_LOG"
if [[ "$1 $2" == "pr list" ]]; then cat "$GH_OPEN" 2>/dev/null || true; fi
GH
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH" GH_LOG="$work/gh.log" GH_OPEN="$work/open"

git init -q --bare "$work/origin.git"
git clone -q "$work/origin.git" "$work/repo" 2>/dev/null
cd "$work/repo"
git config user.name test
git config user.email test@example.com
git checkout -q -b main
printf '# kept repo\n' >README.md
mkdir -p .agents/skills/own
printf 'own skill\n' >.agents/skills/own/SKILL.md
git add -A && git commit -q -m init && git push -q origin main

# A repository with no copy: check names it, sync opens one pull request.
out=$("$sync" check "$source_root" "$work/repo" || true)
expect "check names a missing copy" ".agents/skills/fix-a-defect: missing
.claude/skills/fix-a-defect: not a link to ../../.agents/skills/fix-a-defect" "$out"

REF=v9.8.0 BASE=main "$sync" sync "$source_root" "$work/repo"
expect "one pull request created" "1" "$(grep -c '^pr create ' "$GH_LOG")"
expect "pull request names base, branch and tag" "1" "$(grep -c -- '--base main --head harness-sync/fix-a-defect --title chore(harness): sync fix-a-defect at v9.8.0' "$GH_LOG")"
expect "branch carries only the two paths" $'.agents/skills/fix-a-defect/SKILL.md\n.claude/skills/fix-a-defect' \
  "$(git -C "$work/repo" diff --name-only main harness-sync/fix-a-defect)"
expect "origin has the branch" "1" "$(git -C "$work/origin.git" branch --list harness-sync/fix-a-defect | wc -l | tr -d ' ')"
expect "the copy is byte-equal to the source" "" "$(diff -r "$source_root/.agents/skills/fix-a-defect" "$work/repo/.agents/skills/fix-a-defect")"
expect "the link reads the copy" "../../.agents/skills/fix-a-defect" "$(readlink "$work/repo/.claude/skills/fix-a-defect")"
expect "check passes after sync" "" "$("$sync" check "$source_root" "$work/repo")"

# After merge the copy is current: no second pull request.
git checkout -q main && git merge -q --ff-only harness-sync/fix-a-defect && git push -q origin main
: >"$GH_LOG"
REF=v9.8.0 "$sync" sync "$source_root" "$work/repo"
expect "a current copy opens nothing" "" "$(cat "$GH_LOG")"

# A hand-edited copy is named and replaced by the next sync, which edits the open pull request.
printf 'edited by hand\n' >>.agents/skills/fix-a-defect/SKILL.md
printf 'stray\n' >.agents/skills/fix-a-defect/extra.md
git add -A && git commit -q -m 'edit the copy by hand' && git push -q origin main
out=$("$sync" check "$source_root" "$work/repo" || true)
expect "check names each stale file" $'.agents/skills/fix-a-defect/SKILL.md: differs from the pinned tag\n.agents/skills/fix-a-defect/extra.md: differs from the pinned tag' "$out"
echo 7 >"$GH_OPEN"
REF=v9.9.0 "$sync" sync "$source_root" "$work/repo"
expect "an open pull request is edited, not duplicated" "1 0" "$(grep -c '^pr edit 7 ' "$GH_LOG") $(grep -c '^pr create ' "$GH_LOG")"
expect "the replaced copy is the source again" "" "$(git -C "$work/repo" show harness-sync/fix-a-defect:.agents/skills/fix-a-defect/SKILL.md | diff - "$source_root/.agents/skills/fix-a-defect/SKILL.md")"
expect "the stray file is gone from the branch" "" "$(git -C "$work/repo" ls-tree -r --name-only harness-sync/fix-a-defect | grep extra.md || true)"
expect "the repository's own skill is untouched" "own skill" "$(git -C "$work/repo" show harness-sync/fix-a-defect:.agents/skills/own/SKILL.md)"

# A repository that ignores both synced paths (lifekit-stack ignores /.claude/skills) still gets its
# pull request: the sync stages them by force and decides on the staged diff.
git init -q --bare "$work/origin2.git"
git clone -q "$work/origin2.git" "$work/ignoring" 2>/dev/null
cd "$work/ignoring"
git config user.name test
git config user.email test@example.com
git checkout -q -b main
printf '/.claude/skills\n/.agents/skills/fix-a-defect\n' >.gitignore
printf '# kept repo\n' >README.md
git add -A && git commit -q -m init && git push -q origin main
: >"$GH_LOG"; rm -f "$GH_OPEN"
REF=v9.8.0 "$sync" sync "$source_root" "$work/ignoring"
expect "an ignoring repository still gets one pull request" "1" "$(grep -c '^pr create ' "$GH_LOG")"
expect "its branch carries both paths" $'.agents/skills/fix-a-defect/SKILL.md\n.claude/skills/fix-a-defect' \
  "$(git -C "$work/ignoring" diff --name-only main harness-sync/fix-a-defect)"

if (( fails )); then echo "$fails case(s) failed"; exit 1; fi
echo "all cases passed"
