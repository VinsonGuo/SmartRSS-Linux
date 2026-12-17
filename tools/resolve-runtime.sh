#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Resolve the newest org.freedesktop.Platform runtime branch on Flathub.
# Mirrors the Wire project's approach; the result is rendered into the
# Flatpak manifest and recorded in build-info.json. An advisory check in CI
# reports (but never gates on) a runtime falling behind.
#
# Usage: resolve-runtime.sh           # prints e.g. 25.08
# Env:   RUNTIME_VERSION             # override, skips the lookup

set -euo pipefail

if [ -n "${RUNTIME_VERSION:-}" ]; then
  echo "$RUNTIME_VERSION"
  exit 0
fi

flatpak remote-add --user --if-not-exists flathub \
  https://dl.flathub.org/repo/flathub.flatpakrepo >/dev/null 2>&1 || true

flatpak remote-ls --user flathub --runtime --all --columns=ref 2>/dev/null \
  | sed -n 's|^runtime/org\.freedesktop\.Platform/x86_64/\([0-9][0-9.]*\)$|\1|p' \
  | sort -V | tail -n 1
