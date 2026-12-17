#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build the SmartRSS Flatpak from the upstream prebuilt bundle.
#
# The manifest is rendered from flatpak/<app-id>.flatpak.yml.in with the
# newest Freedesktop runtime and the upstream bundle pinned by URL+SHA-256,
# then built offline (the bundle is the only source). The build fails closed
# via tools/assert-flatpak.mjs if the installed tree is wrong.
#
# Usage: tools/build-flatpak.sh [upstream-tag]
# Env:   UPSTREAM_TAG, SMARTRSS_REPO, OUT_DIR (default dist),
#        WORK_DIR, RUNTIME_VERSION, FLATPAK_BUILDER (default flatpak-builder),
#        RELEASE_DATE (default today, UTC)
#
# Requires: curl, sha256sum, flatpak, flatpak-builder, node.

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/common.sh
source "$ROOT/tools/common.sh"

TAG="${1:-${UPSTREAM_TAG:-}}"
[ -n "$TAG" ] || TAG="$(resolve_upstream_tag)"
[ -n "$TAG" ] || { echo "build-flatpak: could not resolve upstream tag" >&2; exit 1; }
VERSION="$TAG"
RELEASE_DATE="${RELEASE_DATE:-$(date -u +%F)}"
OUT_DIR="${OUT_DIR:-$ROOT/dist}"
WORK_DIR="${WORK_DIR:-$ROOT/build/flatpak-work}"
BUILDER="${FLATPAK_BUILDER:-flatpak-builder}"

for cmd in curl sha256sum "$BUILDER" node; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "build-flatpak: missing command: $cmd" >&2; exit 1; }
done

RUNTIME_VERSION="$("$ROOT/tools/resolve-runtime.sh")"
[ -n "$RUNTIME_VERSION" ] || { echo "build-flatpak: could not resolve Freedesktop runtime" >&2; exit 1; }
echo "build-flatpak: upstream tag $TAG, runtime $RUNTIME_VERSION"

mkdir -p "$WORK_DIR" "$OUT_DIR"
BUNDLE_URL="$(upstream_bundle_url "$TAG")"

# Record the upstream bundle hash BEFORE the build so the manifest pin and
# build-info.json agree. flatpak-builder re-verifies it against the archive.
download_bundle "$TAG" "$WORK_DIR/bundle.zip"
BUNDLE_SHA256="$(sha256sum "$WORK_DIR/bundle.zip" | awk '{print $1}')"
echo "build-flatpak: bundle.zip sha256 $BUNDLE_SHA256"

# Extract this bundle's icon; the hicolor set is generated from it below
# (host-side, before flatpak-builder — the SDK ships no ImageMagick).
mkdir -p "$WORK_DIR/icon-src"
unzip -q -o "$WORK_DIR/bundle.zip" 'bundle/data/flutter_assets/assets/images/icon.png' \
  -d "$WORK_DIR/icon-src"

# Stage sources next to the rendered manifest: the template declares
# ../packaging, ../metadata and ../NOTICE (relative to the manifest file)
# as module sources.
rm -rf "$WORK_DIR/flatpak-src" "$WORK_DIR/packaging" "$WORK_DIR/metadata"
mkdir -p "$WORK_DIR/flatpak-src"
cp -a "$ROOT/packaging" "$WORK_DIR/packaging"
# Overwrite the staged committed icons with ones generated from this exact
# bundle (fallback: committed set, with a warning from generate-icons).
"$ROOT/tools/generate-icons.sh" \
  "$WORK_DIR/icon-src/bundle/data/flutter_assets/assets/images/icon.png" \
  "$WORK_DIR/packaging/icons/hicolor"
cp "$ROOT/NOTICE" "$WORK_DIR/NOTICE"
"$ROOT/tools/render-metadata.sh" "$WORK_DIR/metadata" "$VERSION" "$RELEASE_DATE" "smartrss-flatpak"

sed \
  -e "s|@RUNTIME_VERSION@|${RUNTIME_VERSION}|g" \
  -e "s|@BUNDLE_URL@|${BUNDLE_URL}|g" \
  -e "s|@BUNDLE_SHA256@|${BUNDLE_SHA256}|g" \
  "$ROOT/flatpak/${APP_ID}.flatpak.yml.in" \
  > "$WORK_DIR/flatpak-src/${APP_ID}.flatpak.yml"
cp "$WORK_DIR/flatpak-src/${APP_ID}.flatpak.yml" "$OUT_DIR/${APP_ID}.flatpak.yml"

"$BUILDER" --user --install-deps-from=flathub --force-clean --disable-rofiles-fuse \
  "$WORK_DIR/build" "$WORK_DIR/flatpak-src/${APP_ID}.flatpak.yml"

node "$ROOT/tools/assert-flatpak.mjs" "$WORK_DIR/build"

cat > "$OUT_DIR/flatpak-build-info.json" <<EOF
{
  "schema": 1,
  "app_id": "${APP_ID}",
  "packaging_repo": "${PACKAGING_REPO}",
  "upstream_repo": "${UPSTREAM_REPO}",
  "upstream_tag": "${TAG}",
  "upstream_bundle_sha256": "${BUNDLE_SHA256}",
  "version": "${VERSION}",
  "release_date": "${RELEASE_DATE}",
  "format": "Flatpak",
  "runtime": "org.freedesktop.Platform//${RUNTIME_VERSION}",
  "built_at": "$(date -u +%FT%TZ)"
}
EOF
# build-info.json is the release-level merge target for the publish job.
cp "$OUT_DIR/flatpak-build-info.json" "$OUT_DIR/build-info.json"

echo "build-flatpak: built $APP_ID $VERSION (runtime $RUNTIME_VERSION) in $WORK_DIR/build"
echo "build-flatpak: next: tools/publish-flatpak-repo.sh <build-dir> <repo-dir> <key-id|->"
