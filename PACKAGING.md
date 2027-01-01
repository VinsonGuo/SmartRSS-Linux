# Linux AppImage packaging (maintainer notes)

This repository automatically builds and attaches a self-contained Linux
**AppImage** (with Gear Lever `.zsync` delta updates and Sigstore provenance
attestation) to each published release, repackaging `SmartRSS-linux-x64.tar.gz`
without modifying the SmartRSS binary. See `NOTICE` for the exact packaging
additions.

## What runs when

- `.github/workflows/build-appimage.yml` runs automatically on
  `release: [published]` and can also be triggered manually via
  **Actions → Build Linux AppImage → Run workflow**:
  - `tag`: release tag to package (empty = latest release).
  - `force`: rebuild even if the release already has a `.AppImage` asset.
  - `publish`: set to `false` for a canary run (build + assert + smoke test
    only, without uploading to the release).
- Nothing modifies the release title or release notes; assets are attached
  to the existing release only after artifact assertions and a minimal
  Ubuntu 24.04 headless Xvfb smoke test pass.
- Build and smoke jobs run with `contents: read`; only the `publish` job gets
  write permissions.
- `.github/workflows/lint.yml` runs `shellcheck`, `node --check`,
  `desktop-file-validate`, `appstreamcli validate`, and YAML checks on
  packaging changes.

## Runtime floor and WPE WebKit caching

- Built and smoke-tested on `ubuntu-24.04` (glibc ≥ 2.38/2.39 — runs on
  Ubuntu 24.04 LTS+, Fedora 40+, Debian 13+, Linux Mint 22+, Arch, etc.).
  Standard host-ABI GPU/GL/DRM/Wayland/fontconfig libraries are excluded so
  hardware Impeller rendering uses the host Mesa/NVIDIA drivers cleanly.
- Because an AppImage mounts at a random `/tmp/.mount_*` path at runtime and
  WPE WebKit 2.54 hardcodes `PKGLIBEXECDIR` unless `WEBKIT_EXEC_PATH` is
  enabled, `tools/build-appimage.sh` builds a relocatable WPE WebKit 2.54.6
  stack (`libwpe`, `WPEBackend-fdo`, `wpewebkit` + helper executables).
- **Build time & caching:** A cold WPE WebKit compile takes ~1.5 hours on
  GitHub Actions. The compiled prefix is cached via `actions/cache`, so
  subsequent builds within GitHub's 7-day cache retention window finish in
  **~2 minutes**. If releases are routinely spaced farther than 7 days apart
  and you prefer consistently fast builds, storing the prebuilt WPE WebKit
  prefix in GitHub Container Registry (GHCR) is a clean permanent alternative.

## Gear Lever updates and icons

- Embedded update info points at this repository's latest release:
  `gh-releases-zsync|VinsonGuo|SmartRSS-Linux|latest|SmartRSS-*x86_64.AppImage.zsync`.
  Keep the `.zsync` asset alongside the AppImage so Gear Lever delta updates
  continue working.
- Icons (`32`–`512` hicolor) are generated **at build time** from each
  bundle's own `data/flutter_assets/assets/images/icon.png` via
  `tools/generate-icons.sh` (using ImageMagick). The committed set in
  `packaging/icons/` is only a fallback for build hosts without ImageMagick.

## Local builds

```bash
# Requires: curl, tar, node, readelf (binutils), zsync, imagemagick
# (plus cmake/ninja/meson/git/ruby and WPE -dev packages on a cold WPE cache)
tools/build-appimage.sh v1.2.63
node tools/assert-appimage.mjs dist/SmartRSS-1.2.63-x86_64.AppImage \
  "$(jq -r .upd_info dist/build-info.json)"
xvfb-run -a tools/smoke-test-appimage.sh dist/SmartRSS-1.2.63-x86_64.AppImage
```

## Disabling

Disable the **Build Linux AppImage** workflow in the repository's Actions tab
(or remove `.github/workflows/build-appimage.yml`). Already-published release
assets are unaffected.
