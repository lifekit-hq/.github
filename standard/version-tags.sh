#!/usr/bin/env bash
# Fails when a Version that REPO-STANDARD.md names has no exact tag in this repository.
#
#   standard/version-tags.sh <REPO-STANDARD.md>
#
# Run from the repository root with its tags fetched. Each "Version N.N.N" or "version N.N.N" in the
# file names a release that callers may pin, and every release gets its own exact tag vN.N.N
# (AGENTS.md). The tag is matched exactly, so v9.1 or v9.1.0-rc does not stand for v9.1.0.
set -euo pipefail

file=${1:?usage: version-tags.sh <REPO-STANDARD.md>}
versions=$(grep -oiE 'version [0-9]+\.[0-9]+\.[0-9]+' "$file" | awk '{print $2}' | sort -uV || true)
if [[ -z "$versions" ]]; then
  echo "::error title=Version tags::$file names no Version N.N.N, so there is no tag to check"
  exit 1
fi

tags=$(git tag --list)
failed=0
while IFS= read -r version; do
  if ! grep -qxF "v$version" <<<"$tags"; then
    echo "::error title=Version tags::Version $version is named in $file but its exact tag v$version is missing"
    failed=1
  fi
done <<<"$versions"
exit "$failed"
