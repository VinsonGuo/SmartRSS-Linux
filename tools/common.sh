# SPDX-License-Identifier: MIT
# shellcheck shell=bash
# shellcheck disable=SC2034
#
# Shared constants and helpers for the SmartRSS Linux AppImage packaging scripts.
# Source this file; do not execute it. (SC2034: constants are used by the
# sourcing scripts, not here.)

APP_ID="io.github.vinsonguo.SmartRSS"
APP_NAME="SmartRSS"
UPSTREAM_REPO="${UPSTREAM_REPO:-VinsonGuo/SmartRSS-Linux}"
PACKAGING_REPO="${SMARTRSS_REPO:-VinsonGuo/SmartRSS-Linux}"
DESKTOP_FILE="${APP_ID}.desktop"
METAINFO_FILE="${APP_ID}.metainfo.xml"
BUGTRACKER_URL="${BUGTRACKER_URL:-https://github.com/${PACKAGING_REPO}/issues}"
# Pinned appimagetool (AppImageKit continuous build), verified by SHA-256.
APPIMAGETOOL_URL="${APPIMAGETOOL_URL:-https://github.com/AppImage/AppImageKit/releases/download/continuous/appimagetool-x86_64.AppImage}"
APPIMAGETOOL_SHA256="${APPIMAGETOOL_SHA256:-b90f4a8b18967545fda78a445b27680a1642f1ef9488ced28b65398f2be7add2}"
# Icons are generated from each bundle's own icon.png at build time
# (tools/generate-icons.sh); the committed set in packaging/icons/ is only
# a fallback for build hosts without ImageMagick.

# Print the latest release tag exactly as published (e.g. v1.2.63).
# Authenticate when GH_TOKEN/GITHUB_TOKEN is in the environment.
resolve_upstream_tag() {
  local -a auth=()
  local token="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
  if [ -n "$token" ]; then
    auth=(-H "Authorization: Bearer $token")
  fi
  curl -fsSL -H 'Accept: application/vnd.github+json' "${auth[@]}" \
    "https://api.github.com/repos/${UPSTREAM_REPO}/releases/latest" \
    | sed -n 's/.*"tag_name":[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

# Plain version number for a tag: v1.2.63 -> 1.2.63 (no-op without "v").
version_from_tag() {
  printf '%s' "${1#v}"
}

# Release asset carrying the prebuilt Linux bundle since v1.2.63.
# Layout: ./smartrss, ./lib/, ./data/.
UPSTREAM_ASSET_NAME="SmartRSS-linux-x64.tar.gz"

upstream_asset_url() {
  echo "https://github.com/${UPSTREAM_REPO}/releases/download/$1/${UPSTREAM_ASSET_NAME}"
}

# Download the release bundle tarball for a tag into $2 (file path).
download_asset() {
  local tag="$1" dest="$2"
  curl -fsSL --proto '=https' --tlsv1.2 -o "$dest" "$(upstream_asset_url "$tag")"
}

# Create SONAME symlinks for versioned libraries that ship without them.
fix_lib_soname_symlinks() {
  local dir="$1" f base soname link
  for f in "$dir"/*.so.*.*.*; do
    [ -e "$f" ] || continue
    soname=""
    if command -v readelf >/dev/null 2>&1; then
      soname="$(readelf -d "$f" 2>/dev/null \
        | awk '/SONAME/ {gsub(/[\[\]]/, "", $NF); print $NF; exit}')"
    fi
    if [ -z "$soname" ]; then
      base="$(basename -- "$f")"
      soname="${base%.*.*}"
    fi
    link="$dir/$soname"
    if [ "$f" != "$link" ] && [ ! -e "$link" ]; then
      ln -s "$(basename -- "$f")" "$link"
    fi
  done
}
