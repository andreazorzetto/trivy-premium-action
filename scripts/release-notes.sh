#!/usr/bin/env bash
# Prints the CHANGELOG.md section for one version. Usage: release-notes.sh 2.0.0
set -euo pipefail

version="${1:?usage: release-notes.sh <version>}"
changelog="$(dirname "$0")/../CHANGELOG.md"

notes="$(awk -v version="$version" '
  /^## \[/ { printing = (index($0, "## [" version "]") == 1) ; next }
  printing { print }
' "$changelog")"

if [ -z "${notes//[[:space:]]/}" ]; then
  echo "No section for version ${version} in CHANGELOG.md" >&2
  exit 1
fi

printf '%s\n' "$notes"
