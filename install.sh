#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Install or update the SmartRSS Linux AppImage in the user's
# home directory. Gear Lever is the recommended update path; this script is
# for people who do not use Gear Lever. The desktop entry installed here is
# named com.vinsonguo.flutter_rss_reader.desktop on purpose: it must match
# the application-id baked into the binary for the Wayland window icon and
# dock grouping to work (see packaging/).
#
# Usage: install.sh [--version <tag>] [--dry-run] [--uninstall]

set -euo pipefail
umask 022

REPO="${SMARTRSS_REPO:-VinsonGuo/SmartRSS-Linux}"
APP_ID="com.vinsonguo.flutter_rss_reader"
VERSION=""
DRY_RUN=false
UNINSTALL=false

usage() {
  cat <<'EOF'
Usage: install.sh [options]

  --version <tag>  Install a specific release (e.g. v1.2.44 or 1.2.44)
  --dry-run        Download and verify, but do not write anything
  --uninstall      Remove the AppImage, desktop entry, icon and metainfo
  -h, --help       Show this help

Environment:
  SMARTRSS_REPO    GitHub repository (default: VinsonGuo/SmartRSS-Linux)
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --version)
      VERSION="${2:-}"
      [ -n "$VERSION" ] || { echo "--version needs a value" >&2; exit 1; }
      shift 2
      ;;
    --version=*)
      VERSION="${1#*=}"
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --uninstall)
      UNINSTALL=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
APPIMAGE="$BIN_DIR/smartrss.AppImage"
DESKTOP="$DATA_DIR/applications/${APP_ID}.desktop"
ICON="$DATA_DIR/icons/hicolor/512x512/apps/${APP_ID}.png"
METAINFO="$DATA_DIR/metainfo/${APP_ID}.metainfo.xml"

if $UNINSTALL; then
  rm -f "$APPIMAGE" "$APPIMAGE.old" "$DESKTOP" "$ICON" "$METAINFO"
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$DATA_DIR/applications" >/dev/null 2>&1 || true
  fi
  echo "Removed SmartRSS AppImage integration. Your profile in ~/.local/share/${APP_ID} was kept."
  exit 0
fi

for cmd in curl jq sha256sum; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "Missing required command: $cmd" >&2
    exit 1
  }
done

api="https://api.github.com/repos/$REPO/releases"
if [ -n "$VERSION" ]; then
  case "$VERSION" in
    v*) api="$api/tags/$VERSION" ;;
    *) api="$api/tags/v$VERSION" ;;
  esac
else
  api="$api/latest"
fi

release_json="$(curl -fsSL --proto '=https' --tlsv1.2 \
  -H 'Accept: application/vnd.github+json' "$api")"
tag="$(jq -r '.tag_name' <<<"$release_json")"
appimage_name="$(jq -r '.assets[] | select(.name | endswith(".AppImage")) | .name' <<<"$release_json" | head -1)"

if [ -z "$appimage_name" ] || [ "$appimage_name" = "null" ]; then
  echo "No AppImage asset found in release $tag" >&2
  exit 1
fi

asset_url() {
  jq -r --arg name "$1" '.assets[] | select(.name == $name) | .browser_download_url' \
    <<<"$release_json" | head -1
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

download_asset() {
  local name="$1" url
  url="$(asset_url "$name")"
  if [ -z "$url" ] || [ "$url" = "null" ]; then
    echo "Missing release asset: $name" >&2
    exit 1
  fi
  curl -fsSL --proto '=https' --tlsv1.2 -o "$tmp/$name" "$url"
}

download_asset "$appimage_name"
download_asset smartrss.png
download_asset "${APP_ID}.metainfo.xml"
download_asset SHA256SUMS

(
  cd "$tmp"
  sha256sum -c --ignore-missing SHA256SUMS
)

if $DRY_RUN; then
  echo "Would install $appimage_name ($tag) to $APPIMAGE"
  exit 0
fi

install -d "$BIN_DIR" \
  "$DATA_DIR/applications" \
  "$DATA_DIR/icons/hicolor/512x512/apps" \
  "$DATA_DIR/metainfo"

if [ -f "$APPIMAGE" ]; then
  cp -f "$APPIMAGE" "$APPIMAGE.old"
fi
install -m 755 "$tmp/$appimage_name" "$APPIMAGE.tmp"
mv -f "$APPIMAGE.tmp" "$APPIMAGE"
install -m 644 "$tmp/smartrss.png" "$ICON"
install -m 644 "$tmp/${APP_ID}.metainfo.xml" "$METAINFO"

# The desktop filename MUST be <app-id>.desktop (see header comment).
cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Name=SmartRSS
GenericName=RSS Reader
Comment=AI-powered RSS reader with sync across devices
Exec="$APPIMAGE"
Icon=$APP_ID
Terminal=false
Categories=Network;Feed;
Keywords=rss;feed;reader;sync;news;
StartupWMClass=$APP_ID
Version=1.1
EOF

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$DATA_DIR/applications" >/dev/null 2>&1 || true
fi

echo "Installed SmartRSS $tag to $APPIMAGE"
echo "Previous version (if any) kept as $APPIMAGE.old"
echo "Your existing profile in ~/.local/share/${APP_ID} is reused unchanged."
