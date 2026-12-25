#!/usr/bin/env bash
# Installs the Scorecard CLI (https://github.com/ossf/scorecard) at the pinned version and prints
# the path of its binary on the last line. Pinned here, with the release's checksum, for the same
# reasons as install-yq.sh. A download or checksum failure reads as infra, never as a finding.
set -euo pipefail

version="5.7.0"
# sha256 of the scorecard_<version>_linux_<arch>.tar.gz release asset, from the
# scorecard_checksums.txt of https://github.com/ossf/scorecard/releases/tag/v5.7.0
sha_amd64="3b08ec0a8681806c3e744ec9210742a502c7d66f06f25523b70f7128738235d3"
sha_arm64="4e1e472e629689aff5877ddf160e3df0d0bc9a94694342d91b17a5f3f83581e2"

case "$(uname -m)" in
  aarch64|arm64) arch=arm64; sha=$sha_arm64 ;;
  x86_64|amd64)  arch=amd64; sha=$sha_amd64 ;;
  *) echo "::error::unsupported arch $(uname -m)" >&2; exit 1 ;;
esac

cache="$HOME/.cache/scorecard/$version"
binary="$cache/scorecard"
if [[ ! -x "$binary" ]] || ! "$binary" version >/dev/null 2>&1; then
  mkdir -p "$cache"
  # Runs that share a home folder share this cache: each unpacks in a folder of its own and
  # renames the binary into place, so two first runs never write one file.
  work=$(mktemp -d "$cache/dl.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  if ! curl -sSfL --retry 5 --retry-delay 2 --retry-all-errors \
      "https://github.com/ossf/scorecard/releases/download/v$version/scorecard_${version}_linux_$arch.tar.gz" \
      -o "$work/scorecard.tar.gz"; then
    echo "::error::scorecard download failed (infra) - NOT a finding; retry the job" >&2
    exit 1
  fi
  if ! echo "$sha  $work/scorecard.tar.gz" | sha256sum -c --status; then
    echo "::error::scorecard checksum mismatch (infra) - NOT a finding" >&2
    exit 1
  fi
  tar -xzf "$work/scorecard.tar.gz" -C "$work" scorecard
  chmod 755 "$work/scorecard"
  mv "$work/scorecard" "$binary"
fi
"$binary" version >&2
echo "$binary"
