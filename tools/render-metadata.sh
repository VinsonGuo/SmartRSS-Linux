#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Render the desktop entry and AppStream metainfo templates into a directory.
#
# Usage: render-metadata.sh <out-dir> <version> <release-date YYYY-MM-DD> <exec>

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/common.sh
source "$ROOT/tools/common.sh"

OUT_DIR="${1:?out-dir}"
VERSION="${2:?version}"
DATE="${3:?release date}"
EXEC="${4:?exec line}"

mkdir -p "$OUT_DIR"

sed \
  -e "s|@EXEC@|${EXEC}|g" \
  "$ROOT/packaging/${DESKTOP_FILE}.in" \
  > "$OUT_DIR/${DESKTOP_FILE}"

# Flavor paragraph: this fork renders the unofficial note; the upstream
# packaging (same scripts, SMARTRSS_REPO=VinsonGuo/SmartRSS-Linux) sets
# SMARTRSS_PACKAGING_NOTE to the official wording.
PACKAGING_NOTE="${SMARTRSS_PACKAGING_NOTE:-This Linux package is an unofficial repackaging of the upstream prebuilt bundle (github.com/VinsonGuo/SmartRSS-Linux), built by a community fork. The application binary is unchanged. SmartRSS is a trademark of its author.}"

sed \
  -e "s|@APP_VERSION@|${VERSION}|g" \
  -e "s|@RELEASE_DATE@|${DATE}|g" \
  -e "s|@BUGTRACKER_URL@|${BUGTRACKER_URL}|g" \
  -e "s|@PACKAGING_NOTE@|${PACKAGING_NOTE}|g" \
  "$ROOT/packaging/${METAINFO_FILE}.in" \
  > "$OUT_DIR/${METAINFO_FILE}"
