#!/usr/bin/env bash
# Self-test for standard/landed-subject.sh (R1's check of what a merge queue lands). Intent: the
# captain's ask on LIC-51 and d:d-fzc6nn - the landed subject is the pull request's title plus
# (#N), N read from the gh-readonly-queue branch name, wherever a queue runs. Fixture: the title and
# messages a squash merge of a real pull request produces (#494 and its neighbours). The expected
# subjects are typed here, never computed by the script.
#
#   tests/standard/landed-subject.sh
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../standard/landed-subject.sh"
ref=gh-readonly-queue/main/pr-494-3ad3106f0c1b
title='fix(standard): read the release footer from the pull request description'
fails=0

# case <name> <want: pass|fail> <message> [env...]: MESSAGE and MERGE_REF are set per case, TITLE is
# the pull request's title unless the case gives one.
case_() {
  local name=$1 want=$2 message=$3 out status got
  shift 3
  out=$(env MERGE_REF="${MERGE_REF:-$ref}" MESSAGE="$message" TITLE="$title" "$@" "$script" 2>&1) && status=0 || status=$?
  if [[ $status -eq 0 ]]; then got=pass; else got=fail; fi
  if [[ "$got" == "$want" ]]; then
    echo "ok   $name -> $want"
  else
    echo "FAIL $name: expected $want, got $got (exit $status): $out"
    fails=$((fails + 1))
  fi
}

case_ subject-is-title-and-number pass \
  'fix(standard): read the release footer from the pull request description (#494)

Why: a squash merge keeps the description.'
case_ queue-ref-with-refs-heads-prefix-passes pass \
  'fix(standard): read the release footer from the pull request description (#494)' \
  MERGE_REF=refs/heads/gh-readonly-queue/main/pr-494-3ad3106f0c1b
case_ subject-without-number-fails fail \
  'fix(standard): read the release footer from the pull request description'
case_ subject-with-another-number-fails fail \
  'fix(standard): read the release footer from the pull request description (#495)'
case_ subject-with-a-stale-title-fails fail \
  'fix(standard): read the footer (#494)'
case_ subject-with-the-branch-name-fails fail \
  'gh-readonly-queue/main/pr-494-3ad3106f0c1b (#494)'
case_ number-in-the-body-does-not-count fail \
  'fix(standard): read the release footer from the pull request description

Closes (#494)'
case_ a-body-footer-does-not-change-the-subject pass \
  'fix(standard): read the release footer from the pull request description (#494)

BREAKING CHANGE: the footer moved'
case_ queue-number-is-the-whole-pr-number pass \
  'fix(standard): read the release footer from the pull request description (#4940)' \
  MERGE_REF=gh-readonly-queue/main/pr-4940-abc
case_ branch-that-is-not-a-queue-fails fail \
  'fix(standard): read the release footer from the pull request description (#494)' \
  MERGE_REF=main
case_ queue-branch-without-number-fails fail \
  'fix(standard): read the release footer from the pull request description (#494)' \
  MERGE_REF=gh-readonly-queue/main/abc

((fails == 0)) || { echo "$fails failed"; exit 1; }
echo "landed-subject: passed"
