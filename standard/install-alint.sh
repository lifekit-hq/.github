#!/usr/bin/env bash
# Installs alint at the pinned version and prints the path of its binary on the last line.
# The release asset is pinned by version and sha256; a download or checksum failure reads as
# infra, never as a standard finding.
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
tarball="$cache/alint-v$version-$arch-unknown-linux-musl.tar.gz"
mkdir -p "$cache"
if ! echo "$sha  $tarball" | sha256sum -c --status 2>/dev/null; then
  if ! curl -sSfL --retry 5 --retry-delay 2 --retry-all-errors \
      "https://github.com/zeropier/alint/releases/download/v$version/alint-v$version-$arch-unknown-linux-musl.tar.gz" \
      -o "$tarball.tmp"; then
    echo "::error::alint download failed (infra) - NOT a standard finding; retry the job" >&2
    exit 1
  fi
  if ! echo "$sha  $tarball.tmp" | sha256sum -c --status; then
    echo "::error::alint checksum mismatch (infra) - NOT a standard finding" >&2
    rm -f "$tarball.tmp"
    exit 1
  fi
  mv "$tarball.tmp" "$tarball"
fi
tar -xzf "$tarball" -C "$cache" --strip-components=1
"$cache/alint" --version >&2
echo "$cache/alint"
