#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Runtime smoke test for the SmartRSS Flatpak bundle: install it into the
# user installation, launch under Xvfb, and assert the same healthy-launch
# signals as the AppImage smoke test (window titled "SmartRSS", process
# alive, no GTK icon-load failure).
#
# Usage: xvfb-run -a tools/smoke-test-flatpak.sh <SmartRSS-*.flatpak>

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/common.sh
source "$ROOT/tools/common.sh"

BUNDLE="${1:?path to .flatpak bundle}"
LOG="smoke-flatpak.log"

flatpak install --user -y --noninteractive "$BUNDLE"

rm -f "$LOG"
# Force the X11 fallback socket: with WAYLAND_DISPLAY set (developer
# machines), the app would open on the host compositor instead of Xvfb.
# LIBGL_ALWAYS_SOFTWARE: headless CI runners have no GPU (see AppImage smoke).
env -u WAYLAND_DISPLAY LIBGL_ALWAYS_SOFTWARE=1 flatpak run "$APP_ID" >"$LOG" 2>&1 &
pid=$!

cleanup() {
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  # Exact comm match only: a -f pattern would also match this script's own
  # shell (its command line contains the app id).
  pkill -x smartrss 2>/dev/null || true
}
trap cleanup EXIT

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
  echo "smoke-test-flatpak: no SmartRSS window appeared" >&2
  tail -200 "$LOG" >&2 || true
  exit 1
fi

sleep 2
if grep -q "Error loading icon from file" "$LOG"; then
  echo "smoke-test-flatpak: GTK failed to load the window icon (assets symlink broken?)" >&2
  tail -200 "$LOG" >&2 || true
  exit 1
fi

echo "smoke-test-flatpak: SmartRSS window appeared from the Flatpak, icon loaded"
