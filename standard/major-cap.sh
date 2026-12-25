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
#                own date, else its commit's); the workflow reads them from GitHub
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
elif grep -qiE '^BREAKING[ -]CHANGE:' <<<"$body"; then
  breaking="the body has a BREAKING CHANGE footer"
fi
[[ -n "$breaking" ]] || exit 0

newest_tag="" newest=0
while read -r tag date; do
  [[ "$tag" =~ ^v[1-9][0-9]*\.0\.0$ ]] || continue
  seconds=$(date -u -d "$date" +%s)
  if ((seconds > newest)); then newest=$seconds newest_tag=$tag; fi
done <<<"${TAGS:-}"
[[ -n "$newest_tag" ]] || exit 0

ends=$((newest + cap_days * 86400))
((now < ends)) || exit 0

level=error
if [[ "${STANDARD_REF:-}" =~ ^v([0-9]+)\. ]] && ((BASH_REMATCH[1] < 10)); then level=warning; fi
cap_end=$(date -u -d "@$ends" '+%b %-d, %Y')
msg="A6: this change is a major ($breaking), and the newest major, $newest_tag, is younger than the $cap_days-day cap. The next major may ship from $cap_end. Ship a deprecation as a minor instead: keep the old way working and mark it deprecated."
[[ "$level" == error ]] || msg="$msg This warns in the standard's v9 releases and fails from v10."
echo "::$level title=Major cap::$msg"
[[ "$level" == warning ]]
