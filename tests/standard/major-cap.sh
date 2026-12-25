#!/usr/bin/env bash
# Self-test for standard/major-cap.sh on this repository's real tag dates (git for-each-ref,
# taken 2026-12-25). Intent: the captain's picks on the versioning plan - a repository others
# install from ships at most one major per 90 days counted from its newest vN.0.0 tag, and the
# check fails at once wherever a repository turns it on (cap-in-lifekit-common answer).
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../standard/major-cap.sh"
tags='v2.0.0 2026-12-20T10:23:07+01:00
v3.0.0 2026-12-21T12:01:38Z
v4.0.0 2026-12-21T22:08:00Z
v6.0.0 2026-12-23T11:31:07Z
v7.0.0 2026-12-23T23:14:01Z
v8.0.0 2026-12-23T23:40:05Z
v9.0.0 2026-12-24T08:53:42Z
v9.0.1 2026-12-25T13:18:17Z
v9.0.2 2026-12-25T15:34:16Z'
fails=0

# case <name> <want: pass|fail> [env...]
case_() {
  local name=$1 want=$2 out status got
  shift 2
  out=$(env PUBLISHES=true TITLE='feat(rules)!: drop a rule' BODY= TAGS="$tags" NOW=2026-12-26T00:00:00Z "$@" "$script" 2>&1) && status=0 || status=$?
  case "$out" in
    *::error*) got=fail ;; *) got=pass ;;
  esac
  [[ "$want" == fail ]] && want_status=1 || want_status=0
  if [[ "$got" == "$want" && $status -eq $want_status ]]; then echo "ok   $name -> $want"; else
    echo "FAIL $name: expected $want, got $got (exit $status): $out"; fails=$((fails + 1)); fi
  LAST_OUT=$out
}

case_ inside-the-cap-fails fail
[[ "$LAST_OUT" == *"Mar 24, 2027"* && "$LAST_OUT" == *deprecation* ]] || { echo "FAIL message must name Mar 24, 2027 and a deprecation: $LAST_OUT"; fails=$((fails + 1)); }
case_ footer-without-bang-is-a-major fail TITLE='feat(rules): drop a rule' BODY=$'Why.\n\nBREAKING CHANGE: a rule is gone'
case_ fix-inside-the-cap-passes pass TITLE='fix(standard): read images' BODY='Mentions BREAKING CHANGE: in prose, not a footer start' 
case_ minor-inside-the-cap-passes pass TITLE='feat(rules): add a rule'
case_ day-before-cap-end-fails fail NOW=2027-03-24T08:53:41Z
case_ cap-end-passes pass NOW=2027-03-24T08:53:42Z
case_ outside-the-cap-passes pass NOW=2027-03-25T00:00:00Z
case_ no-major-tag-passes pass TAGS=$'v0.2.0 2026-12-20T10:00:00Z\nv0.3.1 2026-12-22T10:00:00Z'
case_ newest-major-counts-not-patch pass NOW=2027-03-25T00:00:00Z TAGS="$tags"$'\nv9.0.3 2027-03-20T00:00:00Z'
case_ lowercase-footer-is-not-a-major pass TITLE='feat(rules): add a rule' BODY='Breaking change: none'
# What lands: a merge queue's commit message, whatever the pull request's title said (lifekit-common PR 490
# landed under a message the merge itself set).
case_ landing-title-bang-fails fail TITLE= MESSAGE=$'feat(rules)!: drop a rule (#490)\n\nWhy.'
case_ landing-footer-fails fail TITLE= MESSAGE=$'feat(rules): drop a rule (#490)\n\n* a\n\nBREAKING CHANGE: a rule is gone'
case_ landing-message-beats-a-clean-title fail TITLE='feat(rules): add a rule' MESSAGE=$'feat(rules)!: drop a rule (#490)'
case_ landing-minor-passes pass TITLE='feat(rules)!: drop a rule' MESSAGE=$'feat(rules): add a rule (#490)\n\nBody.'
case_ landing-first-line-footer-is-not-a-footer pass TITLE= MESSAGE='BREAKING CHANGE: oops'
case_ not-publishing-passes pass PUBLISHES=false

((fails == 0)) || { echo "$fails failed"; exit 1; }
