#!/usr/bin/env bash
# Self-test for the "Merge pending release PR" step of .github/workflows/weekly-release.yml: the
# step's own script, run as a runner runs it, on recorded readings with a stand-in gh that serves
# them and logs each call, so no real pull request is touched. Intent, from the fix for the Monday
# release failing on a main that requires a merge queue: there the release pull request goes into
# the queue at the commit whose checks passed and keeps its branch; elsewhere the direct squash
# merge stays as it was.
#
#   YQ=<mikefarah yq binary> tests/standard/weekly-release.sh
#
# Readings (tests/standard/weekly-release/): lifekit-hq/lifekit-stack's release pull request #1165,
# its gh pr list and gh pr view answers, check runs and commit status, and isMergeQueueEnabled
# false; finance-sentry's release branch compared with main, level with it, so the step makes no
# branch update; isMergeQueueEnabled true from a bevyengine/bevy pull request, whose main requires a
# merge queue.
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
# does (STUB_QUEUE names the isMergeQueueEnabled reading), logs every call with the values it was
# given, and refuses any call the step is not known to make.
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
serve() { if [[ -n "$filter" ]]; then jq -r "$filter" "$READINGS/$1"; else cat "$READINGS/$1"; fi; }
log() { echo "$*" >>"$GH_LOG"; }
call="${args[*]}"
case $call in
  "pr list --state open --label autorelease: pending --json number") log "pr list"; serve pr-list.json ;;
  "pr view "*" --json headRefName"|"pr view "*" --json headRefOid") log "$call"; serve pr-view.json ;;
  "api repos/$GH_REPO/compare/"*) log "api compare ${call##*/}"; serve compare.json ;;
  "api --paginate repos/$GH_REPO/commits/"*"/check-runs?per_page=100") log "api check-runs"; serve check-runs.json ;;
  "api repos/$GH_REPO/commits/"*"/status") log "api status"; serve status.json ;;
  "api graphql")
    case $query in
      *isMergeQueueEnabled*) log "graphql isMergeQueueEnabled$vars"; serve "$STUB_QUEUE" ;;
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
reads+="|graphql isMergeQueueEnabled owner=lifekit-hq name=lifekit-stack number=$pr"
fails=0

# case_ <name> <isMergeQueueEnabled reading> <expected gh calls after the reads>
case_() {
  local name=$1 reading=$2 want="$reads|$3" got status
  export GH_LOG="$work/$name.log" STUB_QUEUE=$reading
  : >"$GH_LOG"
  # bash -e -o pipefail is how a runner runs a step's script.
  env PATH="$work/bin:$PATH" GH_TOKEN=stand-in GH_REPO=lifekit-hq/lifekit-stack \
    bash --noprofile --norc -eo pipefail "$work/step.sh" >"$work/$name.out" 2>&1 && status=0 || status=$?
  got=$(paste -sd'|' "$GH_LOG")
  if [[ $status -eq 0 && "$got" == "$want" ]]; then
    echo "ok   $name"
  else
    echo "FAIL $name: expected exit 0 with"; tr '|' '\n' <<<"$want" | sed 's/^/       /'
    echo "     got exit $status with"; tr '|' '\n' <<<"$got" | sed 's/^/       /'
    sed 's/^/     out: /' "$work/$name.out"
    fails=$((fails + 1))
  fi
}

queue_id=$(jq -r .data.repository.pullRequest.id "$READINGS/merge-queue-on.json")
case_ main-without-a-queue-squash-merges-and-deletes-the-branch merge-queue-off.json \
  "pr merge $pr --squash --delete-branch --match-head-commit $sha"
case_ main-with-a-queue-enqueues-at-the-checked-commit-and-keeps-the-branch merge-queue-on.json \
  "graphql enqueuePullRequest id=$queue_id sha=$sha"

((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
