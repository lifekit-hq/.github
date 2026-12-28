#!/usr/bin/env bash
# Keeps a repository's copy of the shared harness skill equal to the copy in lifekit-hq/.github at a
# release tag. The copy is two paths, nothing else: the skill folder under .agents/skills and the
# link under .claude/skills that hand-opened Claude Code sessions read.
#
#   standard/harness-sync.sh check <source-root> <target-root>
#   standard/harness-sync.sh sync  <source-root> <target-root>
#   standard/harness-sync.sh bump  <target-root>
#
# check prints one "path: reason" line per difference and exits 1 when there is any.
# sync writes the copy, commits it on one branch of the target and opens or updates one pull request;
# when the base already holds the copy it closes that pull request if one is open.
# Environment for sync: REF (the release tag the copy comes from), BASE (the pull request's base
# branch, default main), BRANCH (default harness-sync/<skill>), GH_TOKEN for gh and git's push.
#
# bump runs on a Dependabot pull request checked out at its head. F7's check compares the copy with
# the tag standard.yml is pinned to, so a pull request that moves that pin fails it until the copy
# moves too, and the weekly sync on the default branch still reads the old pin. When the head pins
# standard.yml to another tag than BASE_SHA does and the repository already holds a copy, bump
# commits the copy at the new tag and pushes it to BRANCH. A repository with no copy is left to the
# weekly sync, which adopts it. Environment for bump: BASE_SHA (the pull request's base commit),
# BRANCH (its head branch), SOURCE_URL (where the tag is fetched from, default lifekit-hq/.github on
# GitHub); the push uses the checkout's credentials.
#
# AndreasAugustin/actions-template-sync was checked and not used: to limit it to one folder every
# repository would carry its own ignore file, and a file the copy drops stays unless its non-default
# force-deletion option is set. repo-file-sync-action needs a central config that writes to every
# repository, which breaks the consumer-pulls rule. peter-evans/create-pull-request would replace only
# the branch and pull request half below.
set -euo pipefail

skills=(fix-a-defect)
paths=()
for skill in "${skills[@]}"; do
  paths+=(".agents/skills/$skill" ".claude/skills/$skill")
done
mode=${1:?usage: harness-sync.sh check|sync <source-root> <target-root>, or bump <target-root>}
case "$mode" in
  bump) dst=$(cd "${2:?target root}" && pwd) ;;
  *) src=$(cd "${2:?source root}" && pwd); dst=$(cd "${3:?target root}" && pwd) ;;
esac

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
  local ref=${REF:?REF is the release tag the copy comes from} base=${BASE:-main} open
  local branch=${BRANCH:-harness-sync/${skills[0]}}
  cd "$dst"
  # The copy is written on the base branch's tree, so a current copy leaves nothing to commit.
  # -f: a repository may ignore these paths (lifekit-stack ignores /.claude/skills); git add refuses
  # an ignored path without it, and git status does not list one, so the staged diff decides.
  write_copy
  git add -f -A -- "${paths[@]}"
  if git diff --cached --quiet -- "${paths[@]}"; then
    echo "harness copy is current at $ref"
    # A copy that reached the base another way, such as on a Dependabot pin bump, leaves an open sync
    # pull request behind it, and merging that would put an older copy back.
    open=$(gh pr list --head "$branch" --state open --json number --jq '.[0].number // empty')
    if [[ -n "$open" ]]; then
      gh pr close "$open" --delete-branch --comment "The copy on $base is already current at $ref, so this pull request is no longer needed."
    fi
    return 0
  fi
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

# Each tag a workflow at <rev> calls standard.yml at, one per line. Only a uses: line counts, so a
# commented example such as the one in standard.yml's own header is not read as a pin.
standard_pins() {
  local re="^[[:space:]-]*uses:[[:space:]]*[\"']?lifekit-hq/\\.github/\\.github/workflows/standard\\.ya?ml@([^[:space:]\"'#]+)"
  local lines status=0
  # git grep exits 1 when nothing matches and above 1 when it cannot read <rev>.
  lines=$(git grep -h -E "$re" "$1" -- '.github/workflows/*.yml' '.github/workflows/*.yaml') || status=$?
  (( status <= 1 )) || return "$status"
  [[ -z "$lines" ]] || sed -E "s|$re.*|\\1|" <<<"$lines" | LC_ALL=C sort -u
}

has_copy() {
  local skill
  for skill in "${skills[@]}"; do
    [[ -e "$dst/.agents/skills/$skill" || -L "$dst/.claude/skills/$skill" ]] && return 0
  done
  return 1
}

bump() {
  local base=${BASE_SHA:?BASE_SHA is the base commit of the pull request}
  local branch=${BRANCH:?BRANCH is the head branch of the pull request}
  local url=${SOURCE_URL:-https://github.com/lifekit-hq/.github.git} new old head
  cd "$dst"
  head=$(git rev-parse HEAD)
  # The checkout fetched only the head; the base commit may be absent.
  git cat-file -e "$base^{commit}" 2>/dev/null || git fetch -q --depth=1 origin "$base"
  new=$(standard_pins HEAD)
  old=$(standard_pins "$base")
  if [[ -z "$new" ]]; then
    echo "no workflow calls standard.yml at a tag; the copy has no pin to follow"
    return 0
  fi
  if [[ "$new" == *$'\n'* ]]; then
    echo "::warning title=F7::standard.yml is called at more than one tag (${new//$'\n'/, }); the copy can equal only one, so none is pushed"
    return 0
  fi
  if [[ "$new" == "$old" ]]; then
    echo "this pull request leaves standard.yml at $new; the copy stays as it is"
    return 0
  fi
  if ! has_copy; then
    echo "this repository holds no copy of the harness skill; the weekly harness-sync.yml adopts it"
    return 0
  fi
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  git init -q "$work/source"
  git -C "$work/source" fetch -q --depth=1 "$url" "$new"
  git -C "$work/source" -c advice.detachedHead=false checkout -q FETCH_HEAD
  src="$work/source"
  write_copy
  git add -f -A -- "${paths[@]}"
  if git diff --cached --quiet -- "${paths[@]}"; then
    echo "harness copy is current at $new"
    return 0
  fi
  # [dependabot skip] lets Dependabot keep rebasing its pull request over this commit; without it
  # Dependabot stops updating a branch someone else pushed to. A rebase drops this commit, and the
  # run the rebase starts pushes it again.
  git commit -q -m "chore(harness): sync ${skills[*]} at $new [dependabot skip]" \
    -m "standard.yml moves from ${old:-no pin} to $new in this pull request, and F7 compares the harness copy with the new tag's."
  # The lease names the commit this run read: a branch Dependabot moved since is left to the run that
  # move starts, and one deleted after its merge is not made again.
  git push -q --force-with-lease="refs/heads/$branch:$head" origin "HEAD:refs/heads/$branch"
  echo "pushed the harness copy at $new onto $branch"
}

case "$mode" in
  check) check ;;
  sync) sync ;;
  bump) bump ;;
  *) echo "unknown mode: $mode" >&2; exit 2 ;;
esac
