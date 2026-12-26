#!/usr/bin/env bash
# Self-test for standard/version-tags.sh. Each case builds a scratch repository whose tags are the
# case's own, with REPO-STANDARD.md lines copied from this repository's text, and expects the
# script to pass or to name exactly the missing tag.
#
#   tests/standard/version-tags.sh
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
check="$here/../../standard/version-tags.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0

# case <name> <expected exit> <expected error text or empty> <tags...>; the standard text is on stdin
case_run() {
  local name=$1 want_status=$2 want_text=$3
  shift 3
  local dir="$work/$name" out status=0
  mkdir -p "$dir"
  cat >"$dir/REPO-STANDARD.md"
  git -C "$dir" init -q
  git -C "$dir" -c user.name=test -c user.email=test@example.invalid commit -q --allow-empty -m init
  for tag in "$@"; do git -C "$dir" tag "$tag"; done
  out=$(cd "$dir" && "$check" REPO-STANDARD.md 2>&1) || status=$?
  if [[ $status -eq $want_status ]] && { [[ -z "$want_text" ]] || grep -qF "$want_text" <<<"$out"; }; then
    echo "ok   $name"
  else
    echo "FAIL $name: exit $status, wanted $want_status; output: $out"
    fails=$((fails + 1))
  fi
}

# Lines copied from REPO-STANDARD.md, where version 9.1.0 is named in lower case and 9.3.1 is named twice.
standard=$'Version 9.3.1. What every kept repository in lifekit-hq and dsdevq has.\nVersion 9.3.1 changes no rule.\nVersion 9.1.0 adds A6\'s cap on majors, held by `check`.\nversion 9.1.0 had added A6\'s cap on majors.\n'

case_run all-named-tags-present 0 "" v9.1.0 v9.3.1 <<<"$standard"
case_run missing-tag-named 1 "Version 9.1.0 is named in REPO-STANDARD.md but its exact tag v9.1.0 is missing" v9.3.1 <<<"$standard"
case_run prefix-is-not-the-tag 1 "its exact tag v9.1.0 is missing" v9.1.0-rc1 v9.1 v9.3.1 <<<"$standard"
case_run no-version-named 1 "names no Version N.N.N" v9.1.0 <<<"Version 5 rests on public standards."

if (( fails )); then
  echo "version-tags: $fails case(s) failed"
  exit 1
fi
echo "version-tags: passed"
