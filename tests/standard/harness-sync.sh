#!/usr/bin/env bash
# Self-test for standard/harness-sync.sh on scratch git repositories.
#
# Intent: a kept repository receives one pull request with the shared skill's copy at the pinned tag,
# a stale copy is named, and a Dependabot pull request that moves the standard.yml pin carries the
# copy at the new tag, so F7 never holds that pull request back. The source is this repository's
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
expect "a current copy opens nothing" "pr list --head harness-sync/fix-a-defect --state open --json number --jq .[0].number // empty" "$(cat "$GH_LOG")"

# A copy that reached the default branch another way, as on a Dependabot pin bump, closes the sync
# pull request still open behind it, which would put an older copy back.
echo 5 >"$GH_OPEN"
: >"$GH_LOG"
REF=v9.8.0 "$sync" sync "$source_root" "$work/repo"
expect "an open sync pull request behind a current copy is closed" "1 0 0" \
  "$(grep -c '^pr close 5 --delete-branch ' "$GH_LOG") $(grep -c '^pr create ' "$GH_LOG") $(grep -c '^pr edit ' "$GH_LOG")"
rm -f "$GH_OPEN"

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

# A Dependabot pull request that moves the standard.yml pin carries the copy at the new tag (bump).
# The standard is a scratch repository with two tags whose skills differ, fetched over file:// as
# GitHub is; the kept repository holds the copy at the old tag. Each run starts from a shallow clone
# of the head commit, as the workflow's checkout does, so the base commit is fetched by its id.
git init -q "$work/standard"
cd "$work/standard"
git config user.name test
git config user.email test@example.com
mkdir -p .agents/skills/fix-a-defect .claude/skills
printf 'the skill as v1.0.0 had it\n' >.agents/skills/fix-a-defect/SKILL.md
ln -s ../../.agents/skills/fix-a-defect .claude/skills/fix-a-defect
git add -A && git commit -q -m old && git tag v1.0.0
rm -rf .agents/skills/fix-a-defect
cp -R "$source_root/.agents/skills/fix-a-defect" .agents/skills/fix-a-defect
git add -A && git commit -q -m new && git tag v1.1.0
export SOURCE_URL="file://$work/standard"

ci_at() { # <tag>: a caller that pins standard.yml at <tag>, beside a commented example of another pin
  printf 'name: CI\non: pull_request\n# Example:\n#     uses: lifekit-hq/.github/.github/workflows/standard.yml@v8.0.0\njobs:\n  standard:\n    uses: lifekit-hq/.github/.github/workflows/standard.yml@%s\n' "$1" >.github/workflows/ci.yml
}
deps_at() { # <tag>: the Dependabot caller, a pin of another shared workflow
  printf 'name: Dependabot\non: pull_request\njobs:\n  dependabot:\n    uses: "lifekit-hq/.github/.github/workflows/dependabot-auto-merge.yml@%s"\n' "$1" >.github/workflows/deps.yaml
}
# <repo> <branch> <message> <edit...>: one commit by Dependabot on <branch> from main, pushed.
dependabot_commit() {
  local repo=$1 branch=$2 message=$3
  shift 3
  git -C "$repo" checkout -q -B "$branch" main
  (cd "$repo" && "$@")
  git -C "$repo" add -A
  git -C "$repo" -c user.name='dependabot[bot]' -c user.email=support@github.com commit -q -m "$message"
  git -C "$repo" push -q --force origin "$branch"
  git -C "$repo" checkout -q main
}
run_bump() { # <origin> <branch> <base sha>: one run of the job on a fresh checkout; prints its output
  rm -rf "$work/job"
  git clone -q --depth 1 --branch "$2" "file://$1" "$work/job" 2>/dev/null
  git -C "$work/job" config user.name 'release-bot[bot]'
  git -C "$work/job" config user.email bot@example.com
  git -C "$work/job" checkout -q --detach
  BASE_SHA=$3 BRANCH=$2 "$sync" bump "$work/job"
}

git init -q --bare "$work/kept.git"
# GitHub takes a push from the shallow clone the workflow's checkout makes, even one that replaces
# the branch, so only the refused non-fast-forward is left to stop a push onto a moved branch.
git -C "$work/kept.git" config receive.shallowUpdate true
git clone -q "$work/kept.git" "$work/kept" 2>/dev/null
cd "$work/kept"
git config user.name test
git config user.email test@example.com
git checkout -q -b main
mkdir -p .github/workflows
ci_at v1.0.0
deps_at v1.0.0
git -C "$work/standard" archive v1.0.0 .agents .claude | tar -x -C "$work/kept"
git add -A && git commit -q -m init && git push -q origin main
base=$(git rev-parse main)
bump_branch=dependabot/github_actions/lifekit-hq/dot-github-v1.1.0
dependabot_commit "$work/kept" "$bump_branch" "chore(deps): bump lifekit-hq/.github from v1.0.0 to v1.1.0" \
  sh -c "sed -i.bak 's/@v1.0.0/@v1.1.0/' .github/workflows/ci.yml .github/workflows/deps.yaml && rm .github/workflows/*.bak"
dependabot_head=$(git -C "$work/kept.git" rev-parse "$bump_branch")
: >"$GH_LOG"

out=$(run_bump "$work/kept.git" "$bump_branch" "$base")
expect "a pin bump pushes the copy" "pushed the harness copy at v1.1.0 onto $bump_branch" "$out"
tip=$(git -C "$work/kept.git" rev-parse "$bump_branch")
expect "the copy is one commit on top of Dependabot's" "$dependabot_head" "$(git -C "$work/kept.git" rev-parse "$tip^")"
expect "its subject names the tag and lets Dependabot rebase over it" "chore(harness): sync fix-a-defect at v1.1.0 [dependabot skip]" \
  "$(git -C "$work/kept.git" log -1 --format=%s "$tip")"
expect "the commit holds only the skill copy" ".agents/skills/fix-a-defect/SKILL.md" \
  "$(git -C "$work/kept.git" diff --name-only "$dependabot_head" "$tip")"
rm -rf "$work/pushed" && git clone -q --branch "$bump_branch" "$work/kept.git" "$work/pushed" 2>/dev/null
expect "F7's check passes on the pushed head against the new tag" "" "$("$sync" check "$work/standard" "$work/pushed")"
expect "the pin bump opens no pull request" "" "$(cat "$GH_LOG")"

out=$(run_bump "$work/kept.git" "$bump_branch" "$base")
expect "the run the push starts finds the copy current" "harness copy is current at v1.1.0" "$out"
expect "and pushes nothing" "$tip" "$(git -C "$work/kept.git" rev-parse "$bump_branch")"

# A Dependabot rebase between the checkout and the push: the push is refused, never forced.
dependabot_commit "$work/kept" "$bump_branch" "chore(deps): bump lifekit-hq/.github from v1.0.0 to v1.1.0" \
  sh -c "sed -i.bak 's/@v1.0.0/@v1.1.0/' .github/workflows/ci.yml .github/workflows/deps.yaml && rm .github/workflows/*.bak"
rm -rf "$work/job"
git clone -q --depth 1 --branch "$bump_branch" "file://$work/kept.git" "$work/job" 2>/dev/null
git -C "$work/job" config user.name 'release-bot[bot]'
git -C "$work/job" config user.email bot@example.com
git -C "$work/kept" checkout -q "$bump_branch"
git -C "$work/kept" -c user.name='dependabot[bot]' -c user.email=support@github.com commit -q --amend -m "chore(deps): bump lifekit-hq/.github from v1.0.0 to v1.1.0 (rebased)"
git -C "$work/kept" push -q --force origin "$bump_branch"
git -C "$work/kept" checkout -q main
rebased=$(git -C "$work/kept.git" rev-parse "$bump_branch")
if BASE_SHA=$base BRANCH=$bump_branch "$sync" bump "$work/job" >/dev/null 2>&1; then
  bad "a branch moved since the checkout: the push should be refused"
else
  ok "a branch moved since the checkout: the push is refused"
fi
expect "Dependabot's rebased commit stays the tip" "$rebased" "$(git -C "$work/kept.git" rev-parse "$bump_branch")"

# A pull request merged and its branch deleted before the push: the branch is not made again.
gone_branch=dependabot/github_actions/merged-early
dependabot_commit "$work/kept" "$gone_branch" "chore(deps): bump lifekit-hq/.github from v1.0.0 to v1.1.0" \
  sh -c "sed -i.bak 's/@v1.0.0/@v1.1.0/' .github/workflows/ci.yml && rm .github/workflows/ci.yml.bak"
rm -rf "$work/job"
git clone -q --depth 1 --branch "$gone_branch" "file://$work/kept.git" "$work/job" 2>/dev/null
git -C "$work/job" config user.name 'release-bot[bot]'
git -C "$work/job" config user.email bot@example.com
git -C "$work/kept.git" branch -q -D "$gone_branch"
if BASE_SHA=$base BRANCH=$gone_branch "$sync" bump "$work/job" >/dev/null 2>&1; then
  bad "a deleted branch: the push should be refused"
else
  ok "a deleted branch: the push is refused"
fi
expect "and the branch stays deleted" "" "$(git -C "$work/kept.git" branch --list "$gone_branch")"

# A Dependabot pull request that leaves the standard.yml pin alone pushes nothing, even where the
# default branch's copy has drifted: the weekly sync owns that repair.
printf 'edited by hand\n' >>.agents/skills/fix-a-defect/SKILL.md
git add -A && git commit -q -m 'edit the copy by hand' && git push -q origin main
base=$(git rev-parse main)
other_branch=dependabot/github_actions/lifekit-hq/dot-github/dependabot-auto-merge-v1.1.0
dependabot_commit "$work/kept" "$other_branch" "chore(deps): bump dependabot-auto-merge.yml to v1.1.0" deps_at v1.1.0
other_head=$(git -C "$work/kept.git" rev-parse "$other_branch")
out=$(run_bump "$work/kept.git" "$other_branch" "$base")
expect "another pin's bump says why it pushes nothing" "this pull request leaves standard.yml at v1.0.0; the copy stays as it is" "$out"
expect "and pushes nothing" "$other_head" "$(git -C "$work/kept.git" rev-parse "$other_branch")"

# Two pins of standard.yml at the head: the copy can equal only one, so nothing is pushed.
split_branch=dependabot/github_actions/split
dependabot_commit "$work/kept" "$split_branch" "chore(deps): bump one caller" \
  sh -c "sed 's/@v1.0.0/@v1.1.0/; s/name: CI/name: CI two/' .github/workflows/ci.yml >.github/workflows/ci-two.yml"
split_head=$(git -C "$work/kept.git" rev-parse "$split_branch")
out=$(run_bump "$work/kept.git" "$split_branch" "$base")
expect "two pins warn and name both tags" "::warning title=F7::standard.yml is called at more than one tag (v1.0.0, v1.1.0); the copy can equal only one, so none is pushed" "$out"
expect "and push nothing" "$split_head" "$(git -C "$work/kept.git" rev-parse "$split_branch")"

# A repository that holds no copy yet is left to the weekly sync, which adopts it.
git init -q --bare "$work/bare-kept.git"
git clone -q "$work/bare-kept.git" "$work/bare-kept" 2>/dev/null
cd "$work/bare-kept"
git config user.name test
git config user.email test@example.com
git checkout -q -b main
mkdir -p .github/workflows
ci_at v1.0.0
git add -A && git commit -q -m init && git push -q origin main
base=$(git rev-parse main)
dependabot_commit "$work/bare-kept" "$bump_branch" "chore(deps): bump lifekit-hq/.github from v1.0.0 to v1.1.0" \
  sh -c "sed -i.bak 's/@v1.0.0/@v1.1.0/' .github/workflows/ci.yml && rm .github/workflows/ci.yml.bak"
no_copy_head=$(git -C "$work/bare-kept.git" rev-parse "$bump_branch")
out=$(run_bump "$work/bare-kept.git" "$bump_branch" "$base")
expect "a repository with no copy is left to the weekly sync" "this repository holds no copy of the harness skill; the weekly harness-sync.yml adopts it" "$out"
expect "and gets no push" "$no_copy_head" "$(git -C "$work/bare-kept.git" rev-parse "$bump_branch")"

if (( fails )); then echo "$fails case(s) failed"; exit 1; fi
echo "all cases passed"
