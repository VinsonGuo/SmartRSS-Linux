#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Generate the hicolor icon set from an upstream bundle icon.png.
#
# Usage: generate-icons.sh <source-icon.png> <dest-hicolor-dir>
#
# Primary path uses ImageMagick (magick/convert) on the build host, so the
# shipped icons always match the bundle being packaged — no committed icon
# state to drift. Fallback (no ImageMagick): copy the committed icon set in
# packaging/icons/hicolor/ and warn.

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/common.sh
source "$ROOT/tools/common.sh"

SRC="${1:?source icon.png}"
DEST="${2:?dest hicolor dir}"

[ -f "$SRC" ] || { echo "generate-icons: source icon not found: $SRC" >&2; exit 1; }
mkdir -p "$DEST"

if command -v magick >/dev/null 2>&1; then
  IM=(magick)
elif command -v convert >/dev/null 2>&1; then
  IM=(convert)
else
  IM=()
fi

if [ "${#IM[@]}" -gt 0 ]; then
  for size in 512 256 128 64 48 32; do
    dir="$DEST/${size}x${size}/apps"
    mkdir -p "$dir"
    "${IM[@]}" "$SRC" -resize "${size}x${size}" "$dir/${APP_ID}.png"
  done
  echo "generate-icons: generated hicolor set from $SRC"
else
  echo "generate-icons: WARNING: ImageMagick not found; falling back to committed icons" >&2
  cp -a "$ROOT/packaging/icons/hicolor/." "$DEST/"
fi
