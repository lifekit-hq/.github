#!/usr/bin/env bash
# A9's Dangerous-Workflow finding, held before merge: fails when a pull request adds a finding of
# Scorecard's Dangerous-Workflow check that its base branch lacks. It runs the same judge as
# health.yml (the Scorecard CLI in local mode, that one check), so a pull request that turns
# Health red is stopped here first. Findings the base already has pass: they are Health's to
# report, and failing on them would break every pull request of a repository that is red today.
#
#   SCORECARD=<binary> dangerous-workflow.sh <base checkout> <head checkout>
#
# A finding reads "Warn: <what>: <file>:<line>". The line is cut, because an unrelated edit above
# a known finding moves it; a second finding of the same kind in the same file still counts as new.
set -euo pipefail

: "${SCORECARD:?SCORECARD is the scorecard binary}"
base=$1 head=$2

findings() {
  local out
  # Local mode needs no token; GITHUB_AUTH_TOKEN is unset so a caller's token is never read.
  # A run that cannot read the check is an infra failure, never a pass.
  out=$(cd "$1" && env -u GITHUB_AUTH_TOKEN -u GITHUB_TOKEN "$SCORECARD" --local . \
    --checks Dangerous-Workflow --format json --show-details) \
    || { echo "::error::scorecard failed on $1 (infra) - NOT a finding" >&2; return 1; }
  # Score -1 means the check could not run (an error, not a clean result).
  jq -e '.checks[0].name == "Dangerous-Workflow" and .checks[0].score >= 0' <<<"$out" >/dev/null \
    || { echo "::error::scorecard did not run Dangerous-Workflow on $1 (infra) - NOT a finding" >&2; return 1; }
  jq -r '.checks[0].details // [] | .[] | sub(":[0-9]+$"; "")' <<<"$out" | sort
}

base_findings=$(findings "$base")
head_findings=$(findings "$head")
added=$(comm -13 <(printf '%s\n' "$base_findings") <(printf '%s\n' "$head_findings") | sed '/^$/d')

if [[ -n "$added" ]]; then
  while IFS= read -r line; do
    echo "::error title=A9 Dangerous-Workflow::this pull request adds a finding its base branch lacks: $line"
  done <<<"$added"
  echo "Scorecard's Dangerous-Workflow check flags these patterns; fix them or restructure the workflow (https://github.com/ossf/scorecard/blob/main/docs/checks.md#dangerous-workflow). A moved or renamed file counts as new." >&2
  exit 1
fi
echo "No Dangerous-Workflow finding added: $(sed '/^$/d' <<<"$head_findings" | wc -l) in the pull request, $(sed '/^$/d' <<<"$base_findings" | wc -l) already in its base."
