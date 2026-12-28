# Sourced by check.sh and health.sh: reads WAIVERS (one "ITEM: reason" per line) into
# `waived`, prints each on every run and stops the run on a malformed line. Both scripts know
# every item, so one repository can pass the same block to standard.yml and health.yml.
# shellcheck shell=bash
# shellcheck disable=SC2034  # `waived` is read by the sourcing script

known_items=" A1 A2 A3 A4 A5 A6 A7 A8 A9 F1 F2 F3 F4 F5 F7 P3 C1 C2 G3 G4 G6 K3 R3 S2 S5 T1 U3 "
declare -A waived=()

read_waivers() {
  local line item reason
  echo "::group::Waivers in force"
  if [[ -z "$(tr -d '[:space:]' <<<"${WAIVERS:-}")" ]]; then
    echo "none"
  else
    while IFS= read -r line; do
      [[ -z "${line//[[:space:]]/}" ]] && continue
      item=${line%%:*}
      reason=${line#*:}
      item=$(tr -d '[:space:]' <<<"$item")
      reason=$(sed 's/^[[:space:]]*//;s/[[:space:]]*$//' <<<"$reason")
      if [[ "$line" != *:* || -z "$reason" || "$known_items" != *" $item "* ]]; then
        echo "::error title=Bad waiver::'$line' must read 'ITEM: reason' with a known item and a non-empty reason"
        exit 1
      fi
      # C1 retired into A5 in version 4; a caller's existing waiver keeps holding.
      [[ "$item" == C1 ]] && item=A5
      waived[$item]=$reason
      echo "$item waived: $reason"
    done <<<"$WAIVERS"
  fi
  echo "::endgroup::"
}
