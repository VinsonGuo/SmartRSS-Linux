#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Runtime smoke test for the SmartRSS AppImage. A Flutter/GTK app has no
# Electron-style log lines to scrape for navigation, so assert the three
# things that prove a healthy launch: the process stays alive, a window
# titled "SmartRSS" appears, and GTK did not fail to load the window icon
# (the AppDir `assets` symlink exists precisely to prevent that warning).
#
# Usage: xvfb-run -a tools/smoke-test-appimage.sh <SmartRSS-*.AppImage>
#        (an extracted squashfs-root directory also works)

set -euo pipefail

TARGET="${1:?path to AppImage or extracted squashfs-root}"
# Resolve to an absolute path: extraction below cd's into a temp dir.
TARGET="$(readlink -f "$TARGET")"
LOG="smoke-appimage.log"

cleanup() {
  if [ -n "${pid:-}" ]; then
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if [ -d "$TARGET" ]; then
  APP_DIR="$TARGET"
else
  EXTRACT_DIR="$(mktemp -d)"
  (cd "$EXTRACT_DIR" && "$TARGET" --appimage-extract >/dev/null 2>&1)
  APP_DIR="$EXTRACT_DIR/squashfs-root"
  trap 'cleanup; rm -rf "$EXTRACT_DIR"' EXIT
fi

[ -x "$APP_DIR/AppRun" ] || { echo "smoke-test-appimage: missing $APP_DIR/AppRun" >&2; exit 2; }

rm -f "$LOG"
# Force the X11 backend: on a Wayland desktop session GTK would otherwise
# open the window on the host compositor, invisible to xwininfo here.
# LIBGL_ALWAYS_SOFTWARE: headless CI runners have no GPU; llvmpipe is enough
# for Flutter's Impeller OpenGLES backend to bring the window up.
env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 "$APP_DIR/AppRun" >"$LOG" 2>&1 &
pid=$!

ok=0
for _ in $(seq 1 90); do
  if ! kill -0 "$pid" 2>/dev/null; then
    break
  fi
  tree="$(xwininfo -root -tree 2>/dev/null || true)"
  if grep -q '"SmartRSS"' <<<"$tree"; then
    ok=1
    break
  fi
  sleep 1
done

if [ "$ok" -ne 1 ]; then
  echo "smoke-test-appimage: no SmartRSS window appeared" >&2
  tail -200 "$LOG" >&2 || true
  exit 1
fi

sleep 2
if ! kill -0 "$pid" 2>/dev/null; then
  echo "smoke-test-appimage: process exited after showing window" >&2
  tail -200 "$LOG" >&2 || true
  exit 1
fi
sleep 5
if ! kill -0 "$pid" 2>/dev/null; then
  echo "smoke-test-appimage: process died within seconds of launch (WPE helpers missing?)" >&2
  tail -200 "$LOG" >&2 || true
  exit 1
fi
if grep -qE 'Unable to spawn a new child process|WPENetworkProcess' "$LOG"; then
  echo "smoke-test-appimage: WPE helper spawn failure in log" >&2
  tail -200 "$LOG" >&2 || true
  exit 1
fi

if grep -q "Error loading icon from file" "$LOG"; then
  echo "smoke-test-appimage: GTK failed to load the window icon (assets symlink broken?)" >&2
  tail -200 "$LOG" >&2 || true
  exit 1
fi

echo "smoke-test-appimage: SmartRSS window appeared, process healthy, icon loaded"
