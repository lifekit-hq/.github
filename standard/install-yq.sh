#!/usr/bin/env bash
# Installs yq (https://github.com/mikefarah/yq) at the pinned version and prints the path of its
# binary on the last line. Pinned here because a self-hosted runner may have no yq, or another
# tool of the same name. A download or checksum failure reads as infra, never as a standard
# finding.
set -euo pipefail

version="4.55.1"
# sha256 of the yq_linux_<arch> release asset, from the `checksums` file of
# https://github.com/mikefarah/yq/releases/tag/v4.55.1
sha_amd64="6e92be74575f4a03255b0aff9f7fcba37071a26c955387d4f62ca21ed4e190e9"
sha_arm64="69d0349df0e6b6bcedc7261d4672c09169505fbbbce277e4a20dcec8ee7580e9"

case "$(uname -m)" in
  aarch64|arm64) arch=arm64; sha=$sha_arm64 ;;
  x86_64|amd64)  arch=amd64; sha=$sha_amd64 ;;
  *) echo "::error::unsupported arch $(uname -m)" >&2; exit 1 ;;
esac

cache="$HOME/.cache/yq/$version"
binary="$cache/yq"
mkdir -p "$cache"
if ! echo "$sha  $binary" | sha256sum -c --status 2>/dev/null; then
  # Runs that share a home folder share this cache, so each downloads to a file of its own beside
  # the binary: two first runs never write one file, and the rename stays within one file system.
  download=$(mktemp "$binary.XXXXXX")
  trap 'rm -f "$download"' EXIT
  if ! curl -sSfL --retry 5 --retry-delay 2 --retry-all-errors \
      "https://github.com/mikefarah/yq/releases/download/v$version/yq_linux_$arch" \
      -o "$download"; then
    echo "::error::yq download failed (infra) - NOT a standard finding; retry the job" >&2
    exit 1
  fi
  if ! echo "$sha  $download" | sha256sum -c --status; then
    echo "::error::yq checksum mismatch (infra) - NOT a standard finding" >&2
    exit 1
  fi
  chmod 755 "$download"
  mv "$download" "$binary"
fi
"$binary" --version >&2
echo "$binary"
