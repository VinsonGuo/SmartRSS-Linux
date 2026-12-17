#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Regenerate the committed hicolor icon set from packaging/icons/icon-1024.png
# (the icon extracted from the upstream bundle). Run this when upstream
# changes its icon, then update ICON_SOURCE_SHA256 in tools/common.sh.
# Requires ImageMagick (convert or magick).

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/common.sh
source "$ROOT/tools/common.sh"

SRC="$ROOT/packaging/icons/icon-1024.png"
DEST="$ROOT/packaging/icons/hicolor"

if command -v magick >/dev/null 2>&1; then
  IM=(magick)
elif command -v convert >/dev/null 2>&1; then
  IM=(convert)
else
  echo "make-icons: ImageMagick (magick or convert) is required" >&2
  exit 1
fi

for size in 512 256 128 64 48 32; do
  dir="$DEST/${size}x${size}/apps"
  mkdir -p "$dir"
  "${IM[@]}" "$SRC" -resize "${size}x${size}" "$dir/${APP_ID}.png"
done

echo "make-icons: icon source sha256 = $(sha256sum "$SRC" | awk '{print $1}')"
echo "make-icons: regenerated $DEST/{512,256,128,64,48,32}x*/apps/${APP_ID}.png"
