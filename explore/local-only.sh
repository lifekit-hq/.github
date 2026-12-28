#!/usr/bin/env bash
# Refuses a target that is not on this runner: explore.yml drives a throwaway stack and never a
# deployed one. Each argument is a URL whose host must be localhost, a loopback address or a
# *.localhost name.
set -euo pipefail

((${#} > 0)) || { echo "usage: local-only.sh <url>..." >&2; exit 2; }
for url in "$@"; do
  host=${url#*://}
  host=${host%%[/?#]*}
  host=${host##*@}
  if [[ $host == \[* ]]; then host=${host%%]*}]; else host=${host%%:*}; fi
  case "$host" in
    localhost | *.localhost | 127.* | "[::1]") ;;
    *)
      echo "::error title=Explore target::$url is not on this runner; explore.yml runs only against the throwaway stack on localhost, never a deployed one"
      exit 1
      ;;
  esac
done
