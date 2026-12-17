#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build the SmartRSS AppImage by repackaging the upstream prebuilt Flutter
# bundle (release asset bundle.zip) unchanged into an AppDir.
#
# Layout (mirrors the bundle so the binary's $ORIGIN/lib RUNPATH and its
# data/flutter_assets/ resolution keep working):
#   AppDir/AppRun                     (cd to AppDir, exec ./smartrss)
#   AppDir/smartrss, lib/, data/      (upstream bundle, verbatim)
#   AppDir/assets -> data/flutter_assets/assets
#                                     (makes the binary's relative
#                                      assets/images/icon.png lookup succeed)
#   AppDir/<app-id>.desktop, .DirIcon, usr/share/{icons,metainfo}
#   AppDir/.upd_info                  (Gear Lever update source, also embedded
#                                      into the runtime ELF section post-build)
#
# Usage: tools/build-appimage.sh [upstream-tag]
# Env:   UPSTREAM_TAG, SMARTRSS_REPO, OUT_DIR (default dist), WORK_DIR,
#        APPIMAGETOOL (path to a local appimagetool AppImage),
#        RELEASE_DATE (default today, UTC)
#
# Requires: curl, unzip, node, readelf (binutils), zsyncmake (zsync package),
# ImageMagick only for tools/make-icons.sh (icons are committed).

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/common.sh
source "$ROOT/tools/common.sh"

TAG="${1:-${UPSTREAM_TAG:-}}"
[ -n "$TAG" ] || TAG="$(resolve_upstream_tag)"
[ -n "$TAG" ] || { echo "build-appimage: could not resolve upstream tag" >&2; exit 1; }
VERSION="$TAG"
RELEASE_DATE="${RELEASE_DATE:-$(date -u +%F)}"
OUT_DIR="${OUT_DIR:-$ROOT/dist}"
WORK_DIR="${WORK_DIR:-$ROOT/build/appimage-work}"

for cmd in curl unzip node readelf sha256sum; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "build-appimage: missing command: $cmd" >&2; exit 1; }
done
command -v zsyncmake >/dev/null 2>&1 || { echo "build-appimage: missing command: zsyncmake (install zsync)" >&2; exit 1; }

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR" "$OUT_DIR"
APPDIR="$WORK_DIR/AppDir"
mkdir -p "$APPDIR"

echo "build-appimage: upstream tag $TAG"
download_bundle "$TAG" "$WORK_DIR/bundle.zip"
BUNDLE_SHA256="$(sha256sum "$WORK_DIR/bundle.zip" | awk '{print $1}')"
echo "build-appimage: bundle.zip sha256 $BUNDLE_SHA256"

unzip -q "$WORK_DIR/bundle.zip" -d "$WORK_DIR/unpacked"
[ -f "$WORK_DIR/unpacked/bundle/smartrss" ] || { echo "build-appimage: unexpected bundle layout" >&2; exit 1; }
cp -a "$WORK_DIR/unpacked/bundle/." "$APPDIR/"
chmod +x "$APPDIR/smartrss"

# Bundle the runtime library closure from the build host into lib/
# (everything ldd resolves for the binary and its plugins, except the
# glibc core set). CI builds on ubuntu-22.04, so bundled libraries stay
# compatible with the documented glibc >= 2.34 floor. Libraries already
# shipped in the upstream bundle take precedence and are never replaced.
# dlopen'ed GObject modules (pango/gdk-pixbuf loaders, IM modules) are not
# part of the ldd closure and remain host-provided.
BLACKLIST=" ld-linux-x86-64.so.2 libc.so.6 libm.so.6 libdl.so.2 libpthread.so.0 libstdc++.so.6 libgcc_s.so.1 "
DEP_PATHS="$(mktemp)"
trap 'rm -f "$DEP_PATHS"' EXIT
while IFS= read -r elf; do
  LD_LIBRARY_PATH="$APPDIR/lib" ldd "$elf" 2>/dev/null \
    | awk '/=> \// {print $3}' >> "$DEP_PATHS" || true
done < <(find "$APPDIR/lib" "$APPDIR/smartrss" -type f 2>/dev/null | sort -u)
BUNDLED_COUNT=0
while IFS= read -r path; do
  if [ -z "$path" ] || [ ! -e "$path" ]; then
    continue
  fi
  base="$(basename "$path")"
  case "$BLACKLIST" in *" $base "*) continue ;; esac
  [ -e "$APPDIR/lib/$base" ] && continue
  cp -L "$path" "$APPDIR/lib/$base"
  BUNDLED_COUNT=$((BUNDLED_COUNT + 1))
done < <(sort -u "$DEP_PATHS")
echo "build-appimage: bundled $BUNDLED_COUNT host libraries into lib/"
for lib in libayatana-appindicator3.so.1 libdbusmenu-glib.so.4 libpulse.so.0; do
  [ -e "$APPDIR/lib/$lib" ] || echo "build-appimage: WARNING: $lib was not bundled (missing on build host?)" >&2
done

# dlopen'ed at runtime by the Flutter engine (not in any DT_NEEDED closure):
# EGL/GLES/GL dispatch libraries. Their DRI driver modules remain
# host-provided, as with most GL-bundling AppImages.
EXTRA_COUNT=0
ldcache="$(ldconfig -p 2>/dev/null || true)"
for lib in libEGL.so.1 libGLESv2.so.2 libGL.so.1 libGLX.so.0 libGLdispatch.so.0; do
  src="$(printf '%s\n' "$ldcache" | awk -v l="$lib" '$1 == l && !found {print $NF; found=1}')"
  if [ -n "$src" ] && [ -e "$src" ] && [ ! -e "$APPDIR/lib/$lib" ]; then
    cp -L "$src" "$APPDIR/lib/$lib"
    EXTRA_COUNT=$((EXTRA_COUNT + 1))
  fi
done
echo "build-appimage: bundled $EXTRA_COUNT dlopen'ed GL libraries into lib/"
[ -e "$APPDIR/lib/libEGL.so.1" ] || echo "build-appimage: WARNING: libEGL.so.1 not bundled (install libegl1 on the build host)" >&2

# The binary loads assets/images/icon.png relative to cwd; the bundle keeps
# it at data/flutter_assets/assets/images/icon.png. Bridge the gap.
ln -s data/flutter_assets/assets "$APPDIR/assets"

install -m 755 "$ROOT/packaging/AppRun" "$APPDIR/AppRun"

# Desktop entry + metainfo (Exec is the in-AppDir binary name; Gear Lever
# rewrites it to the AppImage path on install).
"$ROOT/tools/render-metadata.sh" "$WORK_DIR/metadata" "$VERSION" "$RELEASE_DATE" "smartrss"
install -Dm644 "$WORK_DIR/metadata/${DESKTOP_FILE}" "$APPDIR/${DESKTOP_FILE}"
install -Dm644 "$WORK_DIR/metadata/${METAINFO_FILE}" \
  "$APPDIR/usr/share/metainfo/${METAINFO_FILE}"
# NOTE: no legacy .appdata.xml symlink here — its presence makes
# appimagetool run appstreamcli validation in a context where warnings
# (e.g. desktop-file-not-found) abort the build. .metainfo.xml is the
# current standard name and is what Gear Lever/GNOME Software read.

# Hicolor icons generated from the bundle's own icon.png (falls back to the
# committed set in packaging/icons/ when ImageMagick is unavailable).
"$ROOT/tools/generate-icons.sh" \
  "$APPDIR/data/flutter_assets/assets/images/icon.png" \
  "$APPDIR/usr/share/icons/hicolor"
ln -s "usr/share/icons/hicolor/512x512/apps/${APP_ID}.png" "$APPDIR/.DirIcon"
ln -s "usr/share/icons/hicolor/512x512/apps/${APP_ID}.png" "$APPDIR/${APP_ID}.png"

install -Dm644 "$ROOT/NOTICE" "$APPDIR/NOTICE"

# Gear Lever update info. Keep the owner/repo/glob format and the `latest`
# channel stable: installed clients poll /releases/latest for the .zsync.
UPD_INFO="gh-releases-zsync|${PACKAGING_REPO%%/*}|${PACKAGING_REPO##*/}|latest|${APP_NAME}-*x86_64.AppImage.zsync"
printf '%s' "$UPD_INFO" > "$APPDIR/.upd_info"

# --- appimagetool -----------------------------------------------------------
TOOL="${APPIMAGETOOL:-$WORK_DIR/appimagetool-x86_64.AppImage}"
if [ ! -x "$TOOL" ]; then
  curl -fsSL --proto '=https' --tlsv1.2 -o "$TOOL" "$APPIMAGETOOL_URL"
  chmod +x "$TOOL"
fi
ACTUAL_TOOL_SHA="$(sha256sum "$TOOL" | awk '{print $1}')"
if [ "$ACTUAL_TOOL_SHA" != "$APPIMAGETOOL_SHA256" ]; then
  echo "build-appimage: appimagetool sha256 mismatch (got $ACTUAL_TOOL_SHA)" >&2
  echo "Update APPIMAGETOOL_SHA256 in tools/common.sh after reviewing the new build." >&2
  exit 1
fi

ARTIFACT="${APP_NAME}-${VERSION}-x86_64.AppImage"
echo "build-appimage: running appimagetool"
# --appimage-extract-and-run avoids FUSE (CI containers have no /dev/fuse).
ARCH=x86_64 "$TOOL" --appimage-extract-and-run "$APPDIR" "$OUT_DIR/$ARTIFACT"

# Embed the Gear Lever update string into the runtime's .upd_info section.
node "$ROOT/tools/embed-updateinfo.mjs" "$OUT_DIR/$ARTIFACT" "$UPD_INFO"

# Delta updates for Gear Lever. Relative URL (just the filename), matching
# the proven Wire setup: Gear Lever resolves it against the release asset
# URL it downloaded the .zsync from.
zsyncmake -u "$ARTIFACT" -o "$OUT_DIR/${ARTIFACT}.zsync" "$OUT_DIR/$ARTIFACT"

# Release-side assets.
cp -a "$APPDIR/usr/share/icons/hicolor/512x512/apps/${APP_ID}.png" "$OUT_DIR/smartrss.png"
cp "$WORK_DIR/metadata/${METAINFO_FILE}" "$OUT_DIR/${METAINFO_FILE}"
(
  cd "$OUT_DIR"
  sha256sum "$ARTIFACT" "${ARTIFACT}.zsync" > SHA256SUMS
)

APPIMAGE_SHA256="$(sha256sum "$OUT_DIR/$ARTIFACT" | awk '{print $1}')"
cat > "$OUT_DIR/build-info.json" <<EOF
{
  "schema": 1,
  "app_id": "${APP_ID}",
  "packaging_repo": "${PACKAGING_REPO}",
  "upstream_repo": "${UPSTREAM_REPO}",
  "upstream_tag": "${TAG}",
  "upstream_bundle_sha256": "${BUNDLE_SHA256}",
  "version": "${VERSION}",
  "release_date": "${RELEASE_DATE}",
  "format": "AppImage",
  "appimage": "${ARTIFACT}",
  "appimage_sha256": "${APPIMAGE_SHA256}",
  "upd_info": "${UPD_INFO}",
  "built_at": "$(date -u +%FT%TZ)"
}
EOF

echo "build-appimage: wrote $OUT_DIR/$ARTIFACT (+ .zsync, SHA256SUMS, build-info.json)"
