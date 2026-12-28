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

sed \
  -e "s|@APP_VERSION@|${VERSION}|g" \
  -e "s|@RELEASE_DATE@|${DATE}|g" \
  -e "s|@BUGTRACKER_URL@|${BUGTRACKER_URL}|g" \
  "$ROOT/packaging/${METAINFO_FILE}.in" \
  > "$OUT_DIR/${METAINFO_FILE}"
