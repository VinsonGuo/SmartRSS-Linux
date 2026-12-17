#!/bin/sh
# SPDX-License-Identifier: MIT
#
# Flatpak entry point. The Flutter binary resolves assets relative to its
# own location, so run it in place under /app/smartrss (the `assets` symlink
# staged by the build makes its relative icon lookup succeed).

set -eu

cd /app/smartrss
exec ./smartrss "$@"
