#!/usr/bin/env bash
# Self-test for the "Merge pending release PR" step of .github/workflows/weekly-release.yml: the
# step's own script, run as a runner runs it, on recorded readings with a stand-in gh that serves
# them and logs each call, so no real pull request is touched. Intents:
# - From the fix for the Monday release failing on a main that requires a merge queue: there the
#   release pull request goes into the queue at the commit whose checks passed and keeps its branch;
#   elsewhere the direct squash merge stays as it was.
# - From the Monday release failing on finance-sentry's release pull request #1611: a check run that
#   a newer run of its workflow replaced, such as one Release Please's body edit cancelled after its
#   push, no longer stops the merge; a failed or cancelled check that nothing replaced still does.
#
#   YQ=<mikefarah yq binary> tests/standard/weekly-release.sh
#
# Readings (tests/standard/weekly-release/): lifekit-hq/lifekit-stack's release pull request #1165,
# its gh pr list and gh pr view answers, check runs and commit status, and isMergeQueueEnabled
# false; finance-sentry's release branch compared with main, level with it, so the step makes no
# branch update; isMergeQueueEnabled true from a bevyengine/bevy pull request, whose main requires a
# merge queue; check-runs-replaced.json, the 28 check runs on finance-sentry #1611's head commit,
# where three runs cancelled by the body edit sit beside newer successful runs of the same checks,
# and three workflows each have a job named changes.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
wf="$here/../../.github/workflows/weekly-release.yml"
yq=${YQ:-yq}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export READINGS="$here/weekly-release"

"$yq" -r '.jobs.release.steps[] | select(.name == "Merge pending release PR") | .run' "$wf" >"$work/step.sh"
# shellcheck disable=SC2016  # a GitHub expression is matched as written
if [[ ! -s "$work/step.sh" ]] || grep -qF '${{' "$work/step.sh"; then
  echo "FAIL the merge step is missing or reads a GitHub expression this test cannot evaluate"
  exit 1
fi

mkdir "$work/bin"
# The stand-in answers each read with its recorded reading through the call's --jq filter, as gh
# does (STUB_CHECKS is the check-runs reading's path, STUB_QUEUE names the isMergeQueueEnabled
# reading), logs every call with the values it was given, and refuses any call the step is not
# known to make.
cat >"$work/bin/gh" <<'GH'
#!/usr/bin/env bash
set -euo pipefail
filter="" query="" vars="" args=()
while (($#)); do
  case $1 in
    --jq) filter=$2; shift 2 ;;
    -f|-F) if [[ $2 == query=* ]]; then query=${2#query=}; else vars+=" $2"; fi; shift 2 ;;
    *) args+=("$1"); shift ;;
  esac
done
serve() { if [[ -n "$filter" ]]; then jq -r "$filter" "$1"; else cat "$1"; fi; }
log() { echo "$*" >>"$GH_LOG"; }
call="${args[*]}"
case $call in
  "pr list --state open --label autorelease: pending --json number") log "pr list"; serve "$READINGS/pr-list.json" ;;
  "pr view "*" --json headRefName"|"pr view "*" --json headRefOid") log "$call"; serve "$READINGS/pr-view.json" ;;
  "api repos/$GH_REPO/compare/"*) log "api compare ${call##*/}"; serve "$READINGS/compare.json" ;;
  "api --paginate repos/$GH_REPO/commits/"*"/check-runs?per_page=100") log "api check-runs"; serve "$STUB_CHECKS" ;;
  "api repos/$GH_REPO/commits/"*"/status") log "api status"; serve "$READINGS/status.json" ;;
  "api graphql")
    case $query in
      *isMergeQueueEnabled*) log "graphql isMergeQueueEnabled$vars"; serve "$READINGS/$STUB_QUEUE" ;;
      # GitHub's enqueuePullRequest payload, in the shape its GraphQL schema gives; nothing was queued.
      *enqueuePullRequest*)
        log "graphql enqueuePullRequest$vars"
        echo '{"data":{"enqueuePullRequest":{"mergeQueueEntry":{"position":1,"state":"AWAITING_CHECKS"}}}}' >"$GH_LOG.reply"
        jq -r "$filter" "$GH_LOG.reply" ;;
      *) log "UNEXPECTED graphql $query"; exit 1 ;;
    esac ;;
  "pr merge "*) log "$call" ;;
  *) log "UNEXPECTED gh $call"; exit 1 ;;
esac
GH
chmod +x "$work/bin/gh"

pr=$(jq -r '.[0].number' "$READINGS/pr-list.json")
sha=$(jq -r .headRefOid "$READINGS/pr-view.json")
reads="pr list|pr view $pr --json headRefName|api compare main...release-please--branches--main"
reads+="|pr view $pr --json headRefOid|api check-runs|api status"
queue_read="graphql isMergeQueueEnabled owner=lifekit-hq name=lifekit-stack number=$pr"
fails=0

# case_ <name> <check-runs reading's path> <isMergeQueueEnabled reading> <exit status>
#       <gh calls after the check reads, or "" for none> [a line the step's output must hold]
case_() {
  local name=$1 checks=$2 reading=$3 want_status=$4 want="$reads${5:+|$5}" want_line=${6:-} got status
  export GH_LOG="$work/$name.log" STUB_CHECKS=$checks STUB_QUEUE=$reading
  : >"$GH_LOG"
  # bash -e -o pipefail is how a runner runs a step's script.
  env PATH="$work/bin:$PATH" GH_TOKEN=stand-in GH_REPO=lifekit-hq/lifekit-stack \
    bash --noprofile --norc -eo pipefail "$work/step.sh" >"$work/$name.out" 2>&1 && status=0 || status=$?
  got=$(paste -sd'|' "$GH_LOG")
  if [[ $status -eq $want_status && "$got" == "$want" ]] && { [[ -z "$want_line" ]] || grep -qxF "$want_line" "$work/$name.out"; }; then
    echo "ok   $name"
  else
    echo "FAIL $name: expected exit $want_status with"; tr '|' '\n' <<<"$want" | sed 's/^/       /'
    [[ -z "$want_line" ]] || echo "     and the output line: $want_line"
    echo "     got exit $status with"; tr '|' '\n' <<<"$got" | sed 's/^/       /'
    sed 's/^/     out: /' "$work/$name.out"
    fails=$((fails + 1))
  fi
}

queue_id=$(jq -r .data.repository.pullRequest.id "$READINGS/merge-queue-on.json")
case_ main-without-a-queue-squash-merges-and-deletes-the-branch "$READINGS/check-runs.json" merge-queue-off.json 0 \
  "$queue_read|pr merge $pr --squash --delete-branch --match-head-commit $sha"
case_ main-with-a-queue-enqueues-at-the-checked-commit-and-keeps-the-branch "$READINGS/check-runs.json" merge-queue-on.json 0 \
  "$queue_read|graphql enqueuePullRequest id=$queue_id sha=$sha"

# 28 runs less the 3 cancelled ones that newer runs replaced: 25 count, and the merge goes ahead.
case_ cancelled-runs-a-newer-run-replaced-do-not-stop-the-merge "$READINGS/check-runs-replaced.json" merge-queue-off.json 0 \
  "$queue_read|pr merge $pr --squash --delete-branch --match-head-commit $sha" \
  "All 25 check run(s) passed; commit status: pending (0)"

# The changes job of the workflow run that holds the image builds fails. Another workflow's changes
# job has a newer run, but the image builds have none, so that workflow run still counts.
jq '(.check_runs[] | select(.id == 161361091728) | .conclusion) = "failure"' \
  "$READINGS/check-runs-replaced.json" >"$work/changes-failed.json"
case_ a-failed-check-another-workflow-shares-the-name-of-stops-the-merge "$work/changes-failed.json" merge-queue-off.json 1 "" \
  "changes (failure)"

# Without the body edit's runs, the cancelled runs have nothing newer and stand.
jq '.check_runs |= map(select(.check_suite.id != 141091898872 and .check_suite.id != 141091897626))' \
  "$READINGS/check-runs-replaced.json" >"$work/cancelled-alone.json"
case_ a-cancelled-check-nothing-replaced-stops-the-merge "$work/cancelled-alone.json" merge-queue-off.json 1 "" \
  "standard / standard items (cancelled)"

((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
