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
# The stand-in answers the two reads the script makes (STUB_AUTO_ENABLED: whether auto-merge is
# already on) and refuses the GraphQL mutation when STUB_REFUSE is set, as GitHub does for a pull
# request nothing holds back; every other call is only logged.
cat >"$work/bin/gh" <<'GH'
#!/usr/bin/env bash
all="$*"
case "$all" in
  "pr view"*--json\ autoMergeRequest*) echo "view autoMergeRequest" >>"$GH_LOG"; echo "${STUB_AUTO_ENABLED:-false}" ;;
  "pr view"*--json\ id*) echo "view id" >>"$GH_LOG"; echo PR_node_id ;;
  "api graphql"*enablePullRequestAutoMerge*)
    echo "graphql enablePullRequestAutoMerge" >>"$GH_LOG"
    [[ -z "${STUB_REFUSE:-}" ]] || { echo "Pull request is in clean status" >&2; exit 1; } ;;
  "label create major"*) echo "label create major" >>"$GH_LOG" ;;
  "pr edit"*--add-label\ major) echo "edit add-label major" >>"$GH_LOG" ;;
  "pr merge"*--disable-auto) echo "merge --disable-auto" >>"$GH_LOG" ;;
  *) echo "UNEXPECTED gh $all" >>"$GH_LOG" ;;
esac
GH
chmod +x "$work/bin/gh"
fails=0

# case <name> <fixture> <auto-merge> <expected decision> <expected gh calls, | separated> [env...]
case_() {
  local name=$1 fixture=$2 auto=$3 want=$4 calls=$5 out got
  shift 5
  export GH_LOG="$work/$name.log"
  : >"$GH_LOG"
  out=$(env "$@" PATH="$work/bin:$PATH" UPDATES_JSON="$(cat "$here/dependabot/$fixture.json")" \
    PR_URL=https://github.com/lifekit-hq/example/pull/7 AUTO_MERGE="$auto" "$script" 2>&1) && status=0 || status=$?
  got=$(paste -sd'|' "$GH_LOG")
  if [[ "$want" == fail ]]; then
    if [[ $status -ne 0 && "$got" == "$calls" ]]; then echo "ok   $name -> fails"; else
      echo "FAIL $name: expected a failure with '$calls', got exit $status with '$got'"; fails=$((fails + 1)); fi
  elif [[ $status -eq 0 && "$out" == "decision=$want" && "$got" == "$calls" ]]; then
    echo "ok   $name -> $want"
  else
    echo "FAIL $name: expected '$want' with '$calls', got '$out' with '$got' (exit $status)"
    fails=$((fails + 1))
  fi
}

view="view autoMergeRequest"
idview="view id"
enable="graphql enablePullRequestAutoMerge"
label="label create major"
edit="edit add-label major"
off="merge --disable-auto"
case_ patch-enables-auto-merge patch-npm true auto-merge "$view|$idview|$enable"
case_ minor-enables-auto-merge minor-nuget true auto-merge "$view|$idview|$enable"
case_ group-of-minor-and-patch-enables-auto-merge group-minor-patch true auto-merge "$view|$idview|$enable"
case_ routine-already-on-is-left-alone patch-npm true auto-merge "$view" STUB_AUTO_ENABLED=true
case_ nothing-holding-the-pull-request-fails-instead-of-merging patch-npm true fail "$view|$idview|$enable" STUB_REFUSE=1
case_ major-is-labelled major-actions true major "$view|$label|$edit"
case_ zero-minor-counts-as-major zero-minor-npm true major "$view|$label|$edit"
case_ one-zero-minor-in-a-group-holds-the-group group-with-zero-minor true major "$view|$label|$edit"
case_ unreadable-type-is-not-routine unreadable-update-type true major "$view|$label|$edit"
case_ refreshed-group-turns-auto-merge-off group-with-zero-minor true major "$view|$label|$edit|$off" STUB_AUTO_ENABLED=true
case_ person-merges-routine-when-auto-merge-is-off patch-npm false routine-left-to-a-person "$view"
case_ major-is-labelled-when-auto-merge-is-off major-actions false major "$view|$label|$edit"
case_ empty-reading-stops-the-run empty-output true fail ""

((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
