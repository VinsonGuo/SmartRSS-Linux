#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build the SmartRSS AppImage by repackaging the upstream prebuilt Flutter
# bundle (release asset SmartRSS-linux-x64.tar.gz) unchanged into an AppDir,
# replacing upstream's incomplete libWPEWebKit/libwpe copies (which lack
# helper executables and hardcode a build-host PKGLIBEXECDIR) with a
# relocatable WPE WebKit 2.54.6 build (WEBKIT_EXEC_PATH enabled).
#
# Layout (mirrors the bundle so the binary's $ORIGIN/lib RUNPATH and its
# data/flutter_assets/ resolution keep working):
#   AppDir/AppRun                     (cd to AppDir, export paths, exec ./smartrss)
#   AppDir/smartrss, lib/, data/      (upstream bundle + WPE + host closure)
#   AppDir/libexec/wpe-webkit-2.0/    (WPE helper executables)
#   AppDir/assets -> data/flutter_assets/assets
#                                     (makes the binary's relative
#                                      assets/images/icon.png lookup succeed)
#   AppDir/<app-id>.desktop, .DirIcon, usr/share/{icons,metainfo}
#   AppDir/.upd_info                  (Gear Lever update source, also embedded
#                                      into the runtime ELF section post-build)
#
# Usage: tools/build-appimage.sh [upstream-tag]
# Env:   UPSTREAM_TAG, SMARTRSS_REPO, OUT_DIR (default dist), WORK_DIR,
#        WPE_CACHE_DIR (optional reusable prefix for compiled WPE WebKit),
#        APPIMAGETOOL (path to a local appimagetool AppImage),
#        RELEASE_DATE (default today, UTC)
#
# Requires: curl, tar, node, readelf (binutils), zsyncmake (zsync package);
# plus cmake/ninja/git/meson/ruby and WPE WebKit -dev packages on a cold WPE
# cache (see .github/workflows/build-appimage.yml).

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/common.sh
source "$ROOT/tools/common.sh"

TAG="${1:-${UPSTREAM_TAG:-}}"
[ -n "$TAG" ] || TAG="$(resolve_upstream_tag)"
[ -n "$TAG" ] || { echo "build-appimage: could not resolve upstream tag" >&2; exit 1; }
VERSION="$(version_from_tag "$TAG")"
RELEASE_DATE="${RELEASE_DATE:-$(date -u +%F)}"
OUT_DIR="${OUT_DIR:-$ROOT/dist}"
WORK_DIR="${WORK_DIR:-$ROOT/build/appimage-work}"

for cmd in curl tar node readelf sha256sum; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "build-appimage: missing command: $cmd" >&2; exit 1; }
done
command -v zsyncmake >/dev/null 2>&1 || { echo "build-appimage: missing command: zsyncmake (install zsync)" >&2; exit 1; }

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR" "$OUT_DIR"
APPDIR="$WORK_DIR/AppDir"
mkdir -p "$APPDIR"

echo "build-appimage: upstream tag $TAG"
download_asset "$TAG" "$WORK_DIR/bundle.tar.gz"
BUNDLE_SHA256="$(sha256sum "$WORK_DIR/bundle.tar.gz" | awk '{print $1}')"
echo "build-appimage: ${UPSTREAM_ASSET_NAME} sha256 $BUNDLE_SHA256"

mkdir -p "$WORK_DIR/unpacked"
tar -xzf "$WORK_DIR/bundle.tar.gz" -C "$WORK_DIR/unpacked"
[ -f "$WORK_DIR/unpacked/smartrss" ] || { echo "build-appimage: unexpected bundle layout" >&2; exit 1; }
# Drop macOS AppleDouble files and any upstream share/ tree (the AppDir
# gets this fork's metadata under usr/share/ below).
find "$WORK_DIR/unpacked" -name '._*' -delete
rm -rf "$WORK_DIR/unpacked/share"
cp -a "$WORK_DIR/unpacked/." "$APPDIR/"
chmod +x "$APPDIR/smartrss"

# --- WPE WebKit stack (cached when WPE_CACHE_DIR is populated) --------------
# Upstream's tarball ships libWPEWebKit/libwpe without helper executables
# (WPENetworkProcess/WPEWebProcess/WPEGPUProcess) and compiled against
# glibc 2.43 with a hard-coded build-host PKGLIBEXECDIR. Replacing those two
# libraries with a source-built WPE WebKit 2.54.6 (WEBKIT_EXEC_PATH enabled)
# makes the AppImage self-contained, relocatable under /tmp/.mount_*, and
# compatible with the build host's glibc (Ubuntu 24.04 / glibc 2.39).
WPE_PREFIX="${WPE_CACHE_DIR:-$WORK_DIR/wpe-install}"

wpe_prefix_ready() {
  local p="$1"
  [ -e "$p/lib/libWPEWebKit-2.0.so.1" ] \
    && [ -e "$p/lib/libwpe-1.0.so.1" ] \
    && [ -e "$p/lib/libWPEBackend-fdo-1.0.so.1" ] \
    && [ -x "$p/libexec/wpe-webkit-2.0/WPENetworkProcess" ] \
    && [ -x "$p/libexec/wpe-webkit-2.0/WPEWebProcess" ] \
    && [ -x "$p/libexec/wpe-webkit-2.0/WPEGPUProcess" ]
}

if wpe_prefix_ready "$WPE_PREFIX"; then
  echo "build-appimage: reusing cached WPE WebKit stack from $WPE_PREFIX"
else
  for cmd in cmake ninja git meson python3; do
    command -v "$cmd" >/dev/null 2>&1 || {
      echo "build-appimage: missing command: $cmd (needed to build WPE WebKit)" >&2
      exit 1
    }
  done
  rm -rf "$WPE_PREFIX"
  mkdir -p "$WPE_PREFIX"

  echo "build-appimage: building libwpe 1.16.2 from source"
  git clone --depth 1 --branch "1.16.2" \
    https://github.com/WebPlatformForEmbedded/libwpe.git "$WORK_DIR/libwpe-src"
  [ "$(git -C "$WORK_DIR/libwpe-src" rev-parse HEAD)" = "f9ec67dddde98a89bd0368f6c22e2eec079f36bb" ] \
    || { echo "build-appimage: libwpe checkout is not at the pinned 1.16.2 commit" >&2; exit 1; }
  meson setup "$WORK_DIR/libwpe-build" "$WORK_DIR/libwpe-src" \
    --prefix="$WPE_PREFIX" --buildtype=release -Dlibdir=lib
  meson compile -C "$WORK_DIR/libwpe-build"
  meson install -C "$WORK_DIR/libwpe-build"

  echo "build-appimage: building WPEBackend-fdo 1.14.3 from source"
  git clone --depth 1 --branch "1.14.3" \
    https://github.com/Igalia/WPEBackend-fdo.git "$WORK_DIR/wpebackend-src"
  [ "$(git -C "$WORK_DIR/wpebackend-src" rev-parse HEAD)" = "04ccf2ef1753e72345770fb0a60bf38c5a100de8" ] \
    || { echo "build-appimage: WPEBackend-fdo checkout is not at the pinned 1.14.3 commit" >&2; exit 1; }
  PKG_CONFIG_PATH="$WPE_PREFIX/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}" \
    meson setup "$WORK_DIR/wpebackend-build" "$WORK_DIR/wpebackend-src" \
      --prefix="$WPE_PREFIX" --buildtype=release -Dlibdir=lib
  meson compile -C "$WORK_DIR/wpebackend-build"
  meson install -C "$WORK_DIR/wpebackend-build"

  echo "build-appimage: building unifdef (WPE WebKit build tool)"
  git clone https://github.com/fanf2/unifdef.git "$WORK_DIR/unifdef-src"
  git -C "$WORK_DIR/unifdef-src" checkout --quiet 08d12cd3059fe072929ea001ad9833f5487fd355
  make -C "$WORK_DIR/unifdef-src" CFLAGS="-std=gnu17"
  make -C "$WORK_DIR/unifdef-src" prefix="$WPE_PREFIX" install

  echo "build-appimage: building WPE WebKit 2.54.6 from source"
  curl -fsSL --proto '=https' --tlsv1.2 -o "$WORK_DIR/wpewebkit.tar.xz" \
    "https://wpewebkit.org/releases/wpewebkit-2.54.6.tar.xz"
  echo "4f13364740c9fb2d406fb838f5d0369cfc7e9e8037fee5f42b3c7283ac36ffcb  $WORK_DIR/wpewebkit.tar.xz" | sha256sum -c - >/dev/null
  tar -xJf "$WORK_DIR/wpewebkit.tar.xz" -C "$WORK_DIR"
  # WebKit 2.54 only honors WEBKIT_EXEC_PATH under ENABLE(DEVELOPER_MODE)
  # (removed for release builds in 2.52). Unguard the env lookup so AppRun
  # can redirect helper spawning to the mounted AppDir's libexec tree.
  python3 - "$WORK_DIR/wpewebkit-2.54.6/Source/WebKit/Shared/glib/ProcessExecutablePathGLib.cpp" <<'PYEOF'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
s = p.read_text()
old = "#if ENABLE(DEVELOPER_MODE)"
assert s.count(old) == 2, f"expected 2 DEVELOPER_MODE guards, found {s.count(old)}"
p.write_text(s.replace(old, "#if 1 /* packaging: always honor WEBKIT_EXEC_PATH */"))
PYEOF
  PATH="$WPE_PREFIX/bin:$PATH" \
  PKG_CONFIG_PATH="$WPE_PREFIX/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}" \
    cmake -S "$WORK_DIR/wpewebkit-2.54.6" -B "$WORK_DIR/wpewebkit-build" -G Ninja \
      -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_C_FLAGS="-g0" \
      -DCMAKE_CXX_FLAGS="-g0" \
      -DCMAKE_INSTALL_PREFIX="$WPE_PREFIX" \
      -DCMAKE_INSTALL_LIBDIR=lib \
      -DCMAKE_PREFIX_PATH="$WPE_PREFIX" \
      -DPORT=WPE \
      -DENABLE_DOCUMENTATION=OFF \
      -DENABLE_INTROSPECTION=OFF \
      -DENABLE_MINIBROWSER=OFF \
      -DENABLE_WEBDRIVER=OFF \
      -DENABLE_BUBBLEWRAP_SANDBOX=OFF \
      -DENABLE_SPEECH_SYNTHESIS=OFF \
      -DENABLE_GAMEPAD=OFF \
      -DENABLE_JOURNALD_LOG=OFF \
      -DENABLE_WPE_QT_API=OFF \
      -DENABLE_WPE_PLATFORM=ON \
      -DENABLE_WPE_PLATFORM_HEADLESS=ON \
      -DENABLE_WPE_PLATFORM_DRM=OFF \
      -DUSE_GSTREAMER_TRANSCODER=OFF \
      -DUSE_LIBBACKTRACE=OFF \
      -DUSE_SYSPROF_CAPTURE=OFF \
      -DUSE_AVIF=OFF \
      -DUSE_JPEGXL=OFF
  cmake --build "$WORK_DIR/wpewebkit-build" -j"$(nproc)"
  cmake --install "$WORK_DIR/wpewebkit-build"

  # Keep only runtime files in WPE_PREFIX so CI caching stays lean.
  rm -rf "${WPE_PREFIX:?}/bin" "${WPE_PREFIX:?}/include" "${WPE_PREFIX:?}/share" "${WPE_PREFIX:?}/lib/pkgconfig"
  strip --strip-unneeded "$WPE_PREFIX"/lib/lib*.so.*.* 2>/dev/null || true
  strip --strip-unneeded "$WPE_PREFIX"/libexec/wpe-webkit-2.0/* 2>/dev/null || true
fi

# Replace upstream's incomplete WPE libraries with our relocatable build
# (including dlopen'ed libWPEBackend-fdo and injected-bundle) before the
# ldd closure scan so their dependencies are bundled cleanly.
rm -f "$APPDIR"/lib/libWPEWebKit-2.0.so* "$APPDIR"/lib/libwpe-1.0.so*
cp -a "$WPE_PREFIX"/lib/libWPE*.so* "$WPE_PREFIX"/lib/libwpe*.so* "$APPDIR/lib/"
if [ -d "$WPE_PREFIX/lib/wpe-webkit-2.0" ]; then
  cp -a "$WPE_PREFIX/lib/wpe-webkit-2.0" "$APPDIR/lib/"
fi
mkdir -p "$APPDIR/libexec/wpe-webkit-2.0"
cp -a "$WPE_PREFIX/libexec/wpe-webkit-2.0/." "$APPDIR/libexec/wpe-webkit-2.0/"
fix_lib_soname_symlinks "$APPDIR/lib"

# Bundle the runtime library closure from the build host into lib/
# (everything ldd resolves for the binary, its plugins, and WPE helpers,
# except the standard AppImage host-ABI set: glibc/libstdc++, GPU/GL/DRM/GBM,
# Wayland/X11 core protocol libs, and fontconfig/expat, which must match the
# host's Mesa/NVIDIA drivers and /etc/fonts). CI builds on ubuntu-24.04, so
# the runtime floor is glibc >= 2.38/2.39. Libraries already in $APPDIR/lib
# take precedence and are never replaced.
BLACKLIST=" ld-linux-x86-64.so.2 libc.so.6 libm.so.6 libdl.so.2 libpthread.so.0 librt.so.1 libstdc++.so.6 libgcc_s.so.1 libEGL.so.1 libGLESv2.so.2 libGL.so.1 libGLX.so.0 libGLdispatch.so.0 libdrm.so.2 libgbm.so.1 libwayland-client.so.0 libwayland-egl.so.1 libwayland-server.so.0 libX11.so.6 libX11-xcb.so.1 libxcb.so.1 libfontconfig.so.1 libexpat.so.1 "
DEP_PATHS="$(mktemp)"
DEP_MISSING="$(mktemp)"
trap 'rm -f "$DEP_PATHS" "$DEP_MISSING"' EXIT
while IFS= read -r elf; do
  ldd_out="$(LD_LIBRARY_PATH="$APPDIR/lib" ldd "$elf" 2>/dev/null || true)"
  printf '%s\n' "$ldd_out" | awk '/=> \// {print $3}' >> "$DEP_PATHS"
  # Unresolved on the build host means unresolved on minimal desktops
  # too (the smoke job has no system stack). Fail here with the
  # full list instead of one smoke failure per missing library.
  printf '%s\n' "$ldd_out" | awk '/=> not found/ {print $1}' >> "$DEP_MISSING"
done < <(find "$APPDIR/lib" "$APPDIR/libexec/wpe-webkit-2.0" "$APPDIR/smartrss" -type f 2>/dev/null | sort -u)
if [ -s "$DEP_MISSING" ]; then
  echo "build-appimage: libraries not resolved on this host (install their -dev/runtime packages):" >&2
  sort -u "$DEP_MISSING" >&2
  exit 1
fi
BUNDLED_COUNT=0
while IFS= read -r path; do
  if [ -z "$path" ] || [ ! -e "$path" ]; then
    continue
  fi
  base="$(basename "$path")"
  case "$BLACKLIST" in *" $base "*) continue ;; esac
  case "$base" in libdrm_*.so*) continue ;; esac
  [ -e "$APPDIR/lib/$base" ] && continue
  cp -L "$path" "$APPDIR/lib/$base"
  BUNDLED_COUNT=$((BUNDLED_COUNT + 1))
done < <(sort -u "$DEP_PATHS")
echo "build-appimage: bundled $BUNDLED_COUNT host libraries into lib/"
fix_lib_soname_symlinks "$APPDIR/lib"
[ -e "$APPDIR/lib/libpulse.so.0" ] || echo "build-appimage: WARNING: libpulse.so.0 was not bundled (missing on build host?)" >&2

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
  "upstream_asset": "${UPSTREAM_ASSET_NAME}",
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
