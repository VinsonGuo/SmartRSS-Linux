# SPDX-License-Identifier: MIT
# shellcheck shell=bash
# shellcheck disable=SC2034
#
# Shared constants and helpers for the SmartRSS packaging scripts.
# Source this file; do not execute it. (SC2034: constants are used by the
# sourcing scripts, not here.)

APP_ID="com.vinsonguo.flutter_rss_reader"
APP_NAME="SmartRSS"
UPSTREAM_REPO="${UPSTREAM_REPO:-VinsonGuo/SmartRSS-Linux}"
# Repository that publishes the repackaged artifacts. The Gear Lever update
# metadata and release URLs embed it; an upstream submission would set this
# to VinsonGuo/SmartRSS-Linux.
PACKAGING_REPO="${SMARTRSS_REPO:-VinsonGuo/SmartRSS-Linux}"
DESKTOP_FILE="${APP_ID}.desktop"
METAINFO_FILE="${APP_ID}.metainfo.xml"
# Derived from PACKAGING_REPO so the same scripts work in this fork and in
# an upstream submission (SMARTRSS_REPO=VinsonGuo/SmartRSS-Linux there).
BUGTRACKER_URL="${BUGTRACKER_URL:-https://github.com/${PACKAGING_REPO}/issues}"
FLATPAK_REPO_URL="${FLATPAK_REPO_URL:-https://${PACKAGING_REPO%%/*}.github.io/${PACKAGING_REPO##*/}/flatpak/repo}"
# Pinned appimagetool (AppImageKit continuous build), verified by SHA-256.
APPIMAGETOOL_URL="${APPIMAGETOOL_URL:-https://github.com/AppImage/AppImageKit/releases/download/continuous/appimagetool-x86_64.AppImage}"
APPIMAGETOOL_SHA256="${APPIMAGETOOL_SHA256:-b90f4a8b18967545fda78a445b27680a1642f1ef9488ced28b65398f2be7add2}"
# SHA-256 of packaging/icons/icon-1024.png (extracted from upstream 1.2.44).
# Builds fail closed if the upstream bundle's icon changes without
# regenerating the committed icon set (tools/make-icons.sh).
ICON_SOURCE_SHA256="${ICON_SOURCE_SHA256:-4909c77b7d767f081a3b212d3ec47aa3cefc780319b6ea69ab172c2d6db7559b}"

# Print the latest upstream release tag (plain version number, e.g. 1.2.44).
resolve_upstream_tag() {
  curl -fsSL -H 'Accept: application/vnd.github+json' \
    "https://api.github.com/repos/${UPSTREAM_REPO}/releases/latest" \
    | sed -n 's/.*"tag_name":[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

upstream_bundle_url() {
  echo "https://github.com/${UPSTREAM_REPO}/releases/download/$1/bundle.zip"
}

# Download the upstream bundle for a tag into $1 (file path) and print nothing.
download_bundle() {
  local tag="$1" dest="$2"
  curl -fsSL --proto '=https' --tlsv1.2 -o "$dest" "$(upstream_bundle_url "$tag")"
}

# Verify $1 (bundle root containing data/flutter_assets/...) carries the
# committed 1024px icon; fail closed on drift.
check_icon_source() {
  local bundle_root="$1"
  local icon="${bundle_root}/data/flutter_assets/assets/images/icon.png"
  [ -f "$icon" ] || {
    echo "common: upstream icon missing in bundle: $icon" >&2
    return 1
  }
  local actual
  actual="$(sha256sum "$icon" | awk '{print $1}')"
  if [ "$actual" != "$ICON_SOURCE_SHA256" ]; then
    echo "common: upstream icon changed (sha256 $actual)." >&2
    echo "Regenerate the committed icon set:" >&2
    echo "  cp <bundle>/data/flutter_assets/assets/images/icon.png packaging/icons/icon-1024.png" >&2
    echo "  sha256sum packaging/icons/icon-1024.png   # update ICON_SOURCE_SHA256 in tools/common.sh" >&2
    echo "  tools/make-icons.sh" >&2
    return 1
  fi
}
