#!/usr/bin/env bash
# A6's cap on majors for a repository others install from (REPO-STANDARD.md): a pull request
# title with ! or a body with a BREAKING CHANGE footer is a major, and a major waits while the
# newest vN.0.0 tag is younger than the cap.
#
#   standard/major-cap.sh
#
# Environment:
#   PUBLISHES    true when the repository declares it publishes for others; anything else exits 0
#   TITLE, BODY  the pull request's title and body
#   TAGS         one "<tag> <ISO 8601 date>" per line, the date of each tag (an annotated tag's
#                own date, else its commit's). Unset, the script reads them from GitHub with gh
#                (REPO is owner/name, GH_TOKEN signs in), and only once the change is a major,
#                so a plain pull request never depends on the API.
#   NOW          the clock, ISO 8601 (default: now); injected so the tests can use real dates
#   CAP_DAYS     the cap (default 90)
#   STANDARD_REF the standard's tag in use. A tag below v10 only warns, because the check is new
#                in v9.1.0 and fails from the next major (Adoption); a ref that is not a release
#                tag, as in this repository's self-test, fails.
set -euo pipefail

[[ "${PUBLISHES:-false}" == true ]] || exit 0

title=${TITLE:-}
body=${BODY:-}
cap_days=${CAP_DAYS:-90}
now=$(date -u -d "${NOW:-now}" +%s)

breaking=
if grep -qE '^[A-Za-z]+(\([^)]*\))?!:' <<<"$title"; then
  breaking="the title marks it with !"
elif grep -qE '^BREAKING[ -]CHANGE:' <<<"$body"; then
  breaking="the body has a BREAKING CHANGE footer"
fi
[[ -n "$breaking" ]] || exit 0

if [[ -z "${TAGS+x}" ]]; then
  # An annotated tag carries its own date; a lightweight one has its commit's.
  # The $ names are GraphQL variables, not the shell's.
  # shellcheck disable=SC2016
  TAGS=$(gh api graphql --paginate -F owner="${REPO%/*}" -F name="${REPO#*/}" \
    -f query='query($owner: String!, $name: String!, $endCursor: String) { repository(owner: $owner, name: $name) { refs(refPrefix: "refs/tags/", first: 100, after: $endCursor) { pageInfo { hasNextPage endCursor } nodes { name target { ... on Commit { committedDate } ... on Tag { tagger { date } target { ... on Commit { committedDate } } } } } } } }' \
    --jq '.data.repository.refs.nodes[] | "\(.name) \(.target.tagger.date // .target.committedDate // .target.target.committedDate)"')
fi

newest_tag="" newest=0
while read -r tag date; do
  [[ "$tag" =~ ^v[1-9][0-9]*\.0\.0$ ]] || continue
  seconds=$(date -u -d "$date" +%s)
  if ((seconds > newest)); then newest=$seconds newest_tag=$tag; fi
done <<<"${TAGS:-}"

ends=$((newest + cap_days * 86400))
((now < ends)) || exit 0

level=error
if [[ "${STANDARD_REF:-}" =~ ^v([0-9]+)\. ]] && ((BASH_REMATCH[1] < 10)); then level=warning; fi
cap_end=$(date -u -d "@$ends" '+%b %-d, %Y')
msg="A6: this change is a major ($breaking), and the newest major, $newest_tag, is younger than the $cap_days-day cap. The next major may ship from $cap_end. Ship a deprecation as a minor instead: keep the old way working and mark it deprecated."
[[ "$level" == error ]] || msg="$msg This warns in the standard's v9 releases and fails from v10."
echo "::$level title=Major cap::$msg"
[[ "$level" == warning ]]
