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

if [[ "$routine" != true ]]; then
  # A label that does not exist yet is created once; --force keeps a repeat run quiet.
  gh label create major --force --color B60205 \
    --description "A Dependabot update that needs a person: a major, or a 0.x minor" >/dev/null
  gh pr edit "$PR_URL" --add-label major
  echo "decision=major"
elif [[ "${AUTO_MERGE:-false}" == true ]]; then
  gh pr merge "$PR_URL" --auto --squash
  echo "decision=auto-merge"
else
  echo "decision=routine-left-to-a-person"
fi
