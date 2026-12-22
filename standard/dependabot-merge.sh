#!/usr/bin/env bash
# Decide what a Dependabot pull request gets and do it (REPO-STANDARD.md G4), used by
# dependabot-auto-merge.yml.
#
#   UPDATES_JSON  dependabot/fetch-metadata's updated-dependencies-json output
#   PR_URL        the pull request
#   AUTO_MERGE    "true" turns on GitHub's native auto-merge for a patch or minor update;
#                 anything else leaves the merge to a person
#   GH_TOKEN      the release bot's token, read by gh
#
# A pull request is routine when every dependency in it moves a patch or a minor. A 0.x minor is
# breaking under SemVer's initial-development rule, so it counts as a major, as does any update
# whose type or previous version cannot be read. A major gets the label `major` and waits for its
# per-repository task; a routine one gets auto-merge, which merges once the required checks pass.
set -euo pipefail

: "${UPDATES_JSON:?UPDATES_JSON is required}"
: "${PR_URL:?PR_URL is required}"

# jq's exit status carries the reading: a malformed document must stop the run, not pass as routine.
routine=$(jq -r '
  if type != "array" or length == 0 then false
  else all(.[];
    (.updateType == "version-update:semver-patch")
    or (.updateType == "version-update:semver-minor"
        and ((.prevVersion // "") | test("^v?[1-9][0-9]*\\.")))
  ) end' <<<"$UPDATES_JSON")

# Auto-merge is switched through gh pr view / the GraphQL mutation, never gh pr merge --auto:
# that merges at once when nothing holds the pull request back, before any check has run.
enabled=$(gh pr view "$PR_URL" --json autoMergeRequest --jq '.autoMergeRequest != null')

if [[ "$routine" != true ]]; then
  # A label that does not exist yet is created once; --force keeps a repeat run quiet.
  gh label create major --force --color B60205 \
    --description "A Dependabot update that needs a person: a major, or a 0.x minor" >/dev/null
  gh pr edit "$PR_URL" --add-label major
  # An earlier run may have enabled auto-merge on a pull request Dependabot has since refreshed.
  if [[ "$enabled" == true ]]; then gh pr merge "$PR_URL" --disable-auto; fi
  echo "decision=major"
elif [[ "${AUTO_MERGE:-false}" != true ]]; then
  echo "decision=routine-left-to-a-person"
elif [[ "$enabled" == true ]]; then
  echo "decision=auto-merge"
else
  id=$(gh pr view "$PR_URL" --json id --jq .id)
  # shellcheck disable=SC2016  # $id is a GraphQL variable, not a shell one
  if ! gh api graphql -f id="$id" -f query='
    mutation($id: ID!) {
      enablePullRequestAutoMerge(input: {pullRequestId: $id, mergeMethod: SQUASH}) { clientMutationId }
    }' >/dev/null; then
    echo "::error::GitHub refused auto-merge: no required check holds this pull request back, or Allow auto-merge is off"
    exit 1
  fi
  echo "decision=auto-merge"
fi
