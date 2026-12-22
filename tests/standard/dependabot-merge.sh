#!/usr/bin/env bash
# Self-test for standard/dependabot-merge.sh: the decision on recorded fetch-metadata readings
# (tests/standard/dependabot/*.json) with a stand-in gh that logs its arguments, so no real
# pull request is touched. Intent: G4's merge rule, from the freshness plan's auto-merge answer
# (patch and minor merge once green; a 0.x minor counts as a major; a major gets the label major).
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$here/../../standard/dependabot-merge.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cat >"$work/bin/gh" <<'GH'
#!/usr/bin/env bash
echo "gh $*" >>"$GH_LOG"
GH
chmod +x "$work/bin/gh"
fails=0

# case <name> <fixture> <auto-merge> <expected decision> <expected gh calls, | separated>
case_() {
  local name=$1 fixture=$2 auto=$3 want=$4 calls=$5 out got
  export GH_LOG="$work/$name.log"
  : >"$GH_LOG"
  out=$(PATH="$work/bin:$PATH" UPDATES_JSON="$(cat "$here/dependabot/$fixture.json")" \
    PR_URL=https://github.com/lifekit-hq/example/pull/7 AUTO_MERGE=$auto "$script" 2>&1) && status=0 || status=$?
  got=$(paste -sd'|' "$GH_LOG")
  if [[ "$out" == "decision=$want" && "$got" == "$calls" ]]; then
    echo "ok   $name -> $want"
  elif [[ "$want" == fail && $status -ne 0 && -z "$got" ]]; then
    echo "ok   $name -> fails without touching the pull request"
  else
    echo "FAIL $name: expected '$want' with '$calls', got '$out' with '$got' (exit $status)"
    fails=$((fails + 1))
  fi
}

pr=https://github.com/lifekit-hq/example/pull/7
label="gh label create major --force --color B60205 --description A Dependabot update that needs a person: a major, or a 0.x minor"
case_ patch-merges patch-npm true auto-merge "gh pr merge $pr --auto --squash"
case_ minor-merges minor-nuget true auto-merge "gh pr merge $pr --auto --squash"
case_ group-of-minor-and-patch-merges group-minor-patch true auto-merge "gh pr merge $pr --auto --squash"
case_ major-is-labelled major-actions true major "$label|gh pr edit $pr --add-label major"
case_ zero-minor-counts-as-major zero-minor-npm true major "$label|gh pr edit $pr --add-label major"
case_ one-zero-minor-in-a-group-holds-the-group group-with-zero-minor true major "$label|gh pr edit $pr --add-label major"
case_ unreadable-type-is-not-routine unreadable-update-type true major "$label|gh pr edit $pr --add-label major"
case_ person-merges-routine-when-auto-merge-is-off patch-npm false routine-left-to-a-person ""
case_ major-is-labelled-when-auto-merge-is-off major-actions false major "$label|gh pr edit $pr --add-label major"
case_ empty-reading-stops-the-run empty-output true fail ""

((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
