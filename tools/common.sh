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
# Icons are generated from each bundle's own icon.png at build time
# (tools/generate-icons.sh); the committed set in packaging/icons/ is only
# a fallback for build hosts without ImageMagick.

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

