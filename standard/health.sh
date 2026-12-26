#!/usr/bin/env bash
# The two health items of REPO-STANDARD.md, judged from what GitHub and Scorecard report.
# health.yml fetches the readings; this script only reads them.
#
#   standard/health.sh community <profile.json> <security.json>   A1
#     profile.json   GET /repos/{owner}/{repo}/community/profile
#     security.json  GraphQL repository { isSecurityPolicyEnabled }
#   standard/health.sh score <results.json> <threshold>           A9
#     results.json   scorecard-action's JSON results
#   standard/health.sh codeql <rules.json>                        R3
#     rules.json     GET /repos/{owner}/{repo}/rules/branches/main
#
# Environment: WAIVERS (see waivers.sh), REPO (owner/name, for messages).
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=standard/waivers.sh
source "$here/waivers.sh"

fail() { # fail <item> <message>
  if [[ -n "${waived[$1]+x}" ]]; then
    echo "waived $1: $2"
    return
  fi
  echo "::error title=$1::$2"
  exit 1
}

# warn <item> <message>: a new item warns in the release that adds it (its first release)
warn() {
  [[ -z "${waived[$1]+x}" ]] && echo "::warning title=$1 (new)::$2"
  return 0
}

passed() { # passed <item>
  if [[ -n "${waived[$1]+x}" ]]; then
    echo "::warning title=Stale waiver::$1 is waived ('${waived[$1]}') but the repository passes it; remove the waiver"
  fi
  echo "health: $1 passed ${REPO:+for $REPO}"
}

community() {
  local profile=$1 security=$2 percent policy missing
  percent=$(jq -er '.health_percentage | numbers' "$profile") ||
    fail A1 "A1: the community profile reading holds no health_percentage"
  policy=$(jq -r '.data.repository.isSecurityPolicyEnabled' "$security")
  echo "community profile: ${percent}%, security policy: $policy"
  if [[ "$percent" == 100 && "$policy" == true ]]; then
    passed A1
    return
  fi
  missing=$(jq -r --argjson policy "$([[ "$policy" == true ]] && echo true || echo false)" '
    . as $p
    # GitHub does not document which Reported content value ticks the content reports item. In
    # December 2026 a repository set to All users read content_reports_enabled false for over half
    # an hour, and read true seconds after switching to Prior contributors and collaborators, the
    # value of every organization repository then reading true. So the message names that value.
    | [ (if ($p.description // "") == "" then "a description" else empty end),
        (if $p.files.readme == null then "a README" else empty end),
        (if $p.files.license == null then "a LICENSE" else empty end),
        (if $p.files.code_of_conduct_file == null then "a code of conduct" else empty end),
        (if $p.files.contributing == null then "a CONTRIBUTING file" else empty end),
        (if $p.files.pull_request_template == null then "a pull request template" else empty end),
        (if $p.content_reports_enabled == false then "the setting \"Repository admins accept content reports\" (Settings > Moderation options > Reported content set to \"Prior contributors and collaborators\", not \"All users\")" else empty end)
      ] as $named
    # GitHub reports files.issue_template as null when it only has issue forms, so it counts as
    # missing only when the percentage says more is missing than the other items explain. The
    # profile has 8 items in an organization repository (the one with content_reports_enabled),
    # 7 in a personal one.
    | (if $p | has("content_reports_enabled") then 8 else 7 end) as $total
    | ($total - ($p.health_percentage * $total / 100 | round)) as $short
    | $named
      + (if $p.files.issue_template == null and ($named | length) < $short then ["issue templates"] else [] end)
      + (if $policy then [] else ["a security policy (SECURITY.md)"] end)
    | join("; ")' "$profile")
  fail A1 "A1: community profile at ${percent}%; missing: ${missing:-an item the API does not report}${REPO:+ (https://github.com/$REPO/community)}"
}

score() {
  local results=$1 threshold=$2 total
  if ! jq -en --arg t "$threshold" '$t | tonumber | . >= 0 and . <= 10' >/dev/null 2>&1; then
    echo "::error title=A9::A9: scorecard-threshold '$threshold' is not a number from 0 to 10"
    exit 1
  fi
  # Scorecard reports -1 for a score it could not compute.
  total=$(jq -er '.score | numbers | select(. >= 0)' "$results" 2>/dev/null) ||
    { fail A9 "A9: the Scorecard results hold no score"; return; }
  jq -r '.checks[] | "\(.score)\t\(.name): \(.reason)"' "$results"
  echo "Scorecard score $total, threshold $threshold"
  if jq -en --argjson s "$total" --argjson t "$threshold" '$s >= $t' >/dev/null; then
    passed A9
    return
  fi
  fail A9 "A9: Scorecard score $total is under the threshold $threshold; raise the low checks listed above"
}

codeql() {
  local rules=$1
  if jq -e '[.[] | select(.type == "code_scanning") | .parameters.code_scanning_tools[]?
      | select(.tool == "CodeQL" and .security_alerts_threshold == "medium_or_higher" and .alerts_threshold == "errors")]
      | length > 0' "$rules" >/dev/null; then
    passed R3
    return
  fi
  warn R3 "R3: main has no CodeQL code scanning rule (tool CodeQL, security alerts medium_or_higher, alerts errors); add it to main's ruleset. This warns in version 9.5 and fails from version 10"
}

read_waivers
case "${1:-}" in
  community) community "${2:?profile.json}" "${3:?security.json}" ;;
  score) score "${2:?results.json}" "${3:?threshold}" ;;
  codeql) codeql "${2:?rules.json}" ;;
  *) echo "usage: health.sh community <profile.json> <security.json> | score <results.json> <threshold> | codeql <rules.json>" >&2; exit 2 ;;
esac
