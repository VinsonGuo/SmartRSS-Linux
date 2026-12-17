# Linux packaging (maintainer notes)

This repository's releases also ship Linux **AppImage** and **Flatpak**
packages, built by GitHub Actions from the same `bundle.zip` that the
release already contains. The app binary is never modified — see
`NOTICE` for exactly what the packaging adds around it.

## What runs when

`.github/workflows/package-release.yml` triggers on every published
release (and on manual dispatch). It resolves the tag once, then calls:

- `.github/workflows/build-appimage.yml` — builds
  `SmartRSS-<version>-x86_64.AppImage` (+ `.zsync` for Gear Lever delta
  updates), smoke-tests it headlessly on Ubuntu 22.04, attaches it to the
  release, and attests provenance.
- `.github/workflows/flatpak.yml` — builds the Flatpak off the
  Freedesktop runtime, smoke-tests it, attaches
  `SmartRSS-<version>-x86_64.flatpak`, and — once enabled below —
  publishes the signed repository to GitHub Pages.

Manual runs (`Actions → Package Linux release → Run workflow`) accept a
`tag` (default latest), `force` (rebuild/replace assets), `publish`
(false = canary: build+smoke only), and `target` (all/appimage/flatpak).

Nothing touches the release title or notes. Builds are read-only-token;
only the attach/publish jobs can write.

## AppImage notes

- Built on Ubuntu 22.04 with the full runtime library closure bundled
  (glibc ≥ 2.34 floor). Mesa's EGL vendor driver, fontconfig and GObject
  loader modules are expected from the host, as with most GL apps.
- Gear Lever update metadata embedded in the AppImage points at this
  repository (`gh-releases-zsync|…|latest|SmartRSS-*x86_64.AppImage.zsync`);
  the `.zsync` asset must ship with every AppImage release.
- The desktop entry is deliberately named
  `com.vinsonguo.flutter_rss_reader.desktop` to match the application-id
  baked into the binary — that is what makes the Wayland window icon and
  dock grouping work. Don't rename it.

## Flatpak: enabling the signed repository (optional)

Until you do this, releases still get the single-file `.flatpak` bundle;
only the hosted repository (with `flatpak update`) is missing.

1. **Settings → Pages**: build and deployment source = **GitHub Actions**.
2. Run `tools/flatpak-keygen.sh` on a trusted machine; store the printed
   `FLATPAK_GPG_PRIVATE_KEY` and `FLATPAK_GPG_KEY_ID` as repository
   secrets. Keep an offline backup of the private key file, then delete
   the local copy.
3. Re-run *Package Linux release* (or wait for the next release). The
   step prints `enabled=true` when the secret is visible.

Repository URL once enabled:
`https://vinsonguo.github.io/SmartRSS-Linux/flatpak/repo/` — keep the
app-id, Pages URL and signing key stable afterwards; installed remotes
break if they change. Key rotation = new key + re-add the remote
(`flatpak remote-delete` + `remote-add` from the `.flatpakrepo` URL).

The upstream tray libraries (`libayatana-appindicator`,
`libdbusmenu-glib`) are built from pinned sources inside the Flatpak
manifest because the Freedesktop runtime doesn't ship them and the tray
plugin hard-links them.

## Icons

Generated **at build time** from each bundle's own
`data/flutter_assets/assets/images/icon.png` (`tools/generate-icons.sh`,
needs ImageMagick on the build host — CI installs it). Changing the app
icon upstream therefore needs no packaging change. The committed set in
`packaging/icons/` is only a fallback for hosts without ImageMagick;
refresh it with `tools/make-icons.sh` after copying a new icon there.

## Local builds

```bash
tools/build-appimage.sh <tag>     # needs curl, unzip, node, readelf, zsync, imagemagick
tools/build-flatpak.sh <tag>      # needs flatpak-builder + network (runtime/SDK)
```

Both record the exact `bundle.zip` SHA-256 in `build-info.json`.

## Disabling

Disable the *Package Linux release* workflow in the Actions tab (or
delete `.github/workflows/package-release.yml`). Published assets are
unaffected.
