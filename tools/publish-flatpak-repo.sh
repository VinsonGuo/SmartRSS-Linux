#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Export a flatpak-builder build directory into a signed OSTree repository,
# refresh the static deltas and create a single-file bundle. Adapted from
# the wire-desktop-linux packaging project.
#
# Usage:
#   tools/publish-flatpak-repo.sh <build-dir> <repo-dir> <version> \
#     <key-id|-> [gpg-home] [output-dir]
#
# A key-id of "-" creates an unsigned repository for local testing.
# Production publishing must pass a real key and is restricted to the
# publish job in CI (the build job never sees the signing key).
# Env: FLATPAK_REPO_URL, FLATPAK_RUNTIME_REPO (assembled into the bundle).

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/common.sh
source "$ROOT/tools/common.sh"

if [ "$#" -lt 3 ]; then
  echo "usage: publish-flatpak-repo.sh <build-dir> <repo-dir> <version> <key-id|-> [gpg-home] [output-dir]" >&2
  exit 2
fi

BUILD_DIR="$1"
REPO_DIR="$2"
VERSION="$3"
KEY_ID="${4:--}"
GPG_HOME="${5:-${GNUPGHOME:-$HOME/.gnupg}}"
OUTPUT_DIR="${6:-dist}"

for entry in files export metadata; do
  if [ ! -e "$BUILD_DIR/$entry" ]; then
    echo "publish-flatpak-repo: $BUILD_DIR is not a finalized build directory (missing $entry)" >&2
    exit 1
  fi
done

mkdir -p "$REPO_DIR" "$OUTPUT_DIR"

sign_args=()
if [ "$KEY_ID" != "-" ]; then
  sign_args=(--gpg-sign="$KEY_ID" --gpg-homedir="$GPG_HOME")
fi

flatpak build-export "${sign_args[@]}" "$REPO_DIR" "$BUILD_DIR" stable
flatpak build-update-repo "${sign_args[@]}" \
  --generate-static-deltas --prune --prune-depth=2 "$REPO_DIR"

bundle_args=()
if [ "$KEY_ID" != "-" ]; then
  gpg --homedir "$GPG_HOME" --armor --export "$KEY_ID" > "$OUTPUT_DIR/smartrss.gpg"
  bundle_args+=(--gpg-keys="$OUTPUT_DIR/smartrss.gpg")
fi
if [ -n "${FLATPAK_REPO_URL:-}" ]; then
  bundle_args+=(--repo-url="$FLATPAK_REPO_URL")
fi
if [ -n "${FLATPAK_RUNTIME_REPO:-}" ]; then
  bundle_args+=(--runtime-repo="$FLATPAK_RUNTIME_REPO")
fi

# The bundle carries the same short name as its metadata (single-file
# install), independent of the GitHub release asset name.
flatpak build-bundle "${bundle_args[@]}" "$REPO_DIR" \
  "$OUTPUT_DIR/${APP_NAME}-${VERSION}-x86_64.flatpak" "$APP_ID" stable

echo "publish-flatpak-repo: exported $APP_ID $VERSION to $REPO_DIR"
