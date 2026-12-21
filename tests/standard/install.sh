#!/usr/bin/env bash
# Self-test for standard/install-alint.sh. Runs that share a home folder share its cache and start
# side by side, and a run that starts alint while another call writes the binary fails with "Text
# file busy". So a call leaves a verified binary untouched, and replaces any other binary without
# writing into the file it found.
#
#   tests/standard/install.sh
#
# The installer runs under a scratch home, so it downloads the pinned release once.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
installer="$here/../../standard/install-alint.sh"
home=$(mktemp -d)
trap 'rm -rf "$home"' EXIT
fails=0

install() { HOME=$home "$installer" 2>/dev/null | tail -1; }

# verdict <name> <command that succeeds when the case holds>
verdict() {
  local name=$1
  shift
  if "$@"; then echo "ok   $name"; else echo "FAIL $name"; fails=$((fails + 1)); fi
}

binary=$(install)
if [[ "$binary" != "$home/.cache/alint/"*/alint ]] || ! "$binary" --version >/dev/null; then
  echo "FAIL the first call installed no working binary (it printed '$binary')"
  exit 1
fi
# A second name for the verified file: it keeps that file's inode in use, so a binary the
# installer deletes and writes again cannot get the same inode number back.
verified="$home/verified"
ln "$binary" "$verified"

second_call_leaves_binary_untouched() {
  local before after
  before=$(stat -c '%i %z' "$binary")
  install >/dev/null
  after=$(stat -c '%i %z' "$binary")
  [[ "$before" == "$after" ]]
}
verdict second-call-leaves-binary-untouched second_call_leaves_binary_untouched

# The first 64 KiB of the binary is what an interrupted write leaves behind.
wrong_binary_replaced_not_written_into() {
  head -c 65536 "$verified" >"$home/truncated"
  ln -f "$home/truncated" "$binary"
  local found
  found=$(sha256sum <"$home/truncated")
  install >/dev/null
  cmp -s "$binary" "$verified" && [[ "$(sha256sum <"$home/truncated")" == "$found" ]]
}
verdict wrong-binary-replaced-not-written-into wrong_binary_replaced_not_written_into

if (( fails )); then echo "$fails case(s) failed"; exit 1; fi
echo "all cases passed"
