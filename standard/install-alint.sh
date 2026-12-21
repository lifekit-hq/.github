#!/usr/bin/env bash
# Installs alint at the pinned version and prints the path of its binary on the last line.
# The release asset is pinned by version and sha256; a download or checksum failure reads as
# infra, never as a standard finding.
#
# Runs that share a home folder (self-hosted runners under one user, several working copies on
# one computer) share the cache below and start side by side. So a call leaves a binary that
# matches the verified release asset untouched, and every file it writes is its own until a
# rename gives it the shared name: another run never starts a binary or reads a tarball while it
# is being written, which fails with "Text file busy" or "No such file or directory".
set -euo pipefail

version="0.24.0"
# sha256 of alint-v${version}-<arch>-unknown-linux-musl.tar.gz, from the release asset of the
# same name plus .sha256 at https://github.com/zeropier/alint/releases/tag/v0.24.0
sha_x86_64="8ce7767b2d3da8dcdb932813b2017968403028c67ef4e31bf31b288171a0d5dd"
sha_aarch64="50e72fd78a630fc8f12619666869f40cf9501ce9a010ce8129cfdc4d42f6a129"

case "$(uname -m)" in
  aarch64|arm64) arch=aarch64; sha=$sha_aarch64 ;;
  x86_64|amd64)  arch=x86_64;  sha=$sha_x86_64 ;;
  *) echo "::error::unsupported arch $(uname -m)" >&2; exit 1 ;;
esac

cache="$HOME/.cache/alint/$version"
asset="alint-v$version-$arch-unknown-linux-musl"
tarball="$cache/$asset.tar.gz"
binary="$cache/alint"
mkdir -p "$cache"
# This run's own files sit inside the cache, not in a temp folder: a rename within one file system
# swaps the shared name in one step, where mv across file systems would copy instead.
own=()
trap 'rm -rf "${own[@]}"' EXIT

if ! echo "$sha  $tarball" | sha256sum -c --status 2>/dev/null; then
  download=$(mktemp "$tarball.XXXXXX")
  own+=("$download")
  if ! curl -sSfL --retry 5 --retry-delay 2 --retry-all-errors \
      "https://github.com/zeropier/alint/releases/download/v$version/$asset.tar.gz" \
      -o "$download"; then
    echo "::error::alint download failed (infra) - NOT a standard finding; retry the job" >&2
    exit 1
  fi
  if ! echo "$sha  $download" | sha256sum -c --status; then
    echo "::error::alint checksum mismatch (infra) - NOT a standard finding" >&2
    exit 1
  fi
  mv "$download" "$tarball"
fi

# The release publishes no checksum of the binary itself, so it is compared with the binary inside
# the verified tarball.
want=$(tar -xzOf "$tarball" "$asset/alint" | sha256sum)
if [[ ! -f "$binary" || "$(sha256sum <"$binary")" != "$want" ]]; then
  staging=$(mktemp -d "$cache/.staging.XXXXXX")
  own+=("$staging")
  tar -xzf "$tarball" -C "$staging" --strip-components=1 "$asset/alint"
  mv "$staging/alint" "$binary"
fi
"$binary" --version >&2
echo "$binary"
