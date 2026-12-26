#!/usr/bin/env bash
# R1's check of what lands (REPO-STANDARD.md, section 4): the squash settings make a squash
# commit's subject the pull request's title and its number, "title (#N)". A merge queue lands
# its own commit, and no pull request check reads that commit, so this reads it on the merge
# group: the queue's branch names the pull request, N, and the subject must be its title and N.
#
#   standard/landed-subject.sh
#
# Environment:
#   MERGE_REF    the merge group's head branch, gh-readonly-queue/<base>/pr-<N>-<sha>; GitHub's
#                payload may carry it with the refs/heads/ prefix
#   MESSAGE      the merge group's head commit message; its first line is the subject that lands
#   TITLE        the pull request's title. Unset, the script reads it from GitHub with gh (REPO is
#                owner/name, GH_TOKEN signs in), so a test can give it.
#   REPO         owner/name, read only when TITLE is unset
set -euo pipefail
: "${MERGE_REF:?}" "${MESSAGE?}"

if [[ ! "$MERGE_REF" =~ (^|/)gh-readonly-queue/[^/]+/pr-([0-9]+)- ]]; then
  echo "::error title=Landed subject (R1)::the merge group's branch $MERGE_REF is not a merge queue branch, so the pull request it lands is unknown"
  exit 1
fi
number=${BASH_REMATCH[2]}

if [[ -z "${TITLE+x}" ]]; then
  TITLE=$(gh api "repos/$REPO/pulls/$number" --jq .title)
fi

subject=${MESSAGE%%$'\n'*}
expected="$TITLE (#$number)"
if [[ "$subject" == "$expected" ]]; then
  exit 0
fi
echo "::error title=Landed subject (R1)::R1: the queue would land the subject \"$subject\", but a squash merge of pull request #$number takes its title and number: \"$expected\". The repository's squash commit title is PR_TITLE, which makes the subject the title and number."
exit 1
