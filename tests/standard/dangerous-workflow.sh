#!/usr/bin/env bash
# Self-test for standard/dangerous-workflow.sh with the real Scorecard CLI. Intent: the check
# fails only when a pull request adds a Dangerous-Workflow finding its base branch lacks (the
# goal of the task that added it, shaped on A6's precedent of failing at once because it only
# fails new regressions). The workflow is the pattern that turned a kept repository's Health red:
# a pull_request_target workflow that checks out the pull request's head.
#
#   tests/standard/dangerous-workflow.sh
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$here/../../standard/dangerous-workflow.sh"
SCORECARD=$("$here/../../standard/install-scorecard.sh" | tail -1)
export SCORECARD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0

clean='name: ci
on: pull_request
jobs:
  test:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v7
      - run: make test
'
# shellcheck disable=SC2016  # the expression is GitHub's, not the shell's
unsafe='name: label
on: pull_request_target
jobs:
  label:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v7
        with:
          ref: ${{ github.event.pull_request.head.sha }}
      - run: make label
'

# repo <dir> <workflow file=text>...
repo() {
  local dir=$1
  shift
  mkdir -p "$dir/.github/workflows"
  git -C "$dir" init -q
  while (($#)); do printf '%s' "${1#*=}" >"$dir/.github/workflows/${1%%=*}"; shift; done
}

# case_ <name> <want: pass|fail> <base dir> <head dir>
case_() {
  local out status got
  out=$("$script" "$3" "$4" 2>&1) && status=0 || status=$?
  [[ $status -eq 0 ]] && got=pass || got=fail
  if [[ "$got" == "$2" ]]; then echo "ok   $1 -> $2"; else
    echo "FAIL $1: expected $2, got $got: $out"; fails=$((fails + 1)); fi
  LAST_OUT=$out
}

repo "$work/clean" "ci.yml=$clean"
repo "$work/clean-too" "ci.yml=$clean"
repo "$work/unsafe" "ci.yml=$clean" "label.yml=$unsafe"
repo "$work/unsafe-moved" "ci.yml=$clean" "label.yml=$(printf '# a comment above\n# another\n%s' "$unsafe")"
repo "$work/unsafe-twice" "ci.yml=$clean" "label.yml=$unsafe" "label2.yml=$unsafe"

case_ adds-a-finding fail "$work/clean" "$work/unsafe"
[[ "$LAST_OUT" == *"untrusted code checkout"* && "$LAST_OUT" == *"label.yml"* ]] || { echo "FAIL message must name the finding and file: $LAST_OUT"; fails=$((fails + 1)); }
case_ no-finding-either-side pass "$work/clean" "$work/clean-too"
case_ finding-already-in-base pass "$work/unsafe" "$work/unsafe"
case_ known-finding-moved-by-an-edit pass "$work/unsafe" "$work/unsafe-moved"
case_ pull-request-removes-the-finding pass "$work/unsafe" "$work/clean"
case_ a-second-finding-while-base-is-red-names-only-the-new-one fail "$work/unsafe" "$work/unsafe-twice"
[[ "$LAST_OUT" == *"label2.yml"* && "$LAST_OUT" != *"label.yml"* ]] || { echo "FAIL only the new file is named: $LAST_OUT"; fails=$((fails + 1)); }

((fails == 0)) || { echo "$fails failed"; exit 1; }
