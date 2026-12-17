#!/usr/bin/env node
// SPDX-License-Identifier: MIT
//
// Assert the installed /app tree of a flatpak-builder build directory:
// desktop entry (Wayland app-id match), metainfo, icons, wrapper, bundle
// layout and license placement.
//
// Usage: node tools/assert-flatpak.mjs <build-dir>

import fs from 'node:fs';
import path from 'node:path';

const APP_ID = 'com.vinsonguo.flutter_rss_reader';
const [buildDir] = process.argv.slice(2);
if (!buildDir) {
  console.error('usage: assert-flatpak.mjs <build-dir>');
  process.exit(2);
}

const failures = [];
function check(ok, label) {
  console.log(`${ok ? 'ok' : 'FAIL'}  ${label}`);
  if (!ok) failures.push(label);
}

const app = path.join(buildDir, 'files');
const read = (rel) => {
  const p = path.join(app, rel);
  return fs.existsSync(p) ? fs.readFileSync(p, 'utf8') : '';
};
const isExec = (rel) => {
  try {
    fs.accessSync(path.join(app, rel), fs.constants.X_OK);
    return true;
  } catch {
    return false;
  }
};

check(fs.existsSync(path.join(buildDir, 'metadata')), 'flatpak metadata present');

const desktop = read(`share/applications/${APP_ID}.desktop`);
check(desktop.includes(`StartupWMClass=${APP_ID}`), 'desktop StartupWMClass matches app-id');
check(desktop.includes(`Icon=${APP_ID}`), 'desktop Icon names the app-id icon');
check(/^Exec=smartrss-flatpak$/m.test(desktop), 'desktop Exec is the flatpak wrapper');

const metainfo = read(`share/metainfo/${APP_ID}.metainfo.xml`);
check(metainfo.includes(`<id>${APP_ID}</id>`), 'metainfo id matches app-id');
check(
  metainfo.includes(`<launchable type="desktop-id">${APP_ID}.desktop</launchable>`),
  'metainfo launchable matches desktop file',
);

for (const size of [512, 256, 128, 64, 48, 32]) {
  check(
    fs.existsSync(path.join(app, `share/icons/hicolor/${size}x${size}/apps/${APP_ID}.png`)),
    `hicolor ${size} icon present`,
  );
}

check(isExec('bin/smartrss-flatpak'), 'flatpak wrapper is executable');
check(isExec('smartrss/smartrss'), 'smartrss binary is executable');
check(
  fs.existsSync(path.join(app, 'smartrss/lib/libflutter_linux_gtk.so')),
  'Flutter engine library present',
);
check(
  fs.existsSync(path.join(app, 'lib/libayatana-appindicator3.so.1')),
  'libayatana-appindicator3 bundled (not in Freedesktop runtime)',
);
check(
  fs.existsSync(path.join(app, 'lib/libdbusmenu-glib.so.4')),
  'libdbusmenu-glib bundled (not in Freedesktop runtime)',
);
check(
  fs.existsSync(path.join(app, 'smartrss/data/flutter_assets/assets/images/icon.png')),
  'assets symlink resolves to flutter_assets icon',
);
check(
  fs.existsSync(path.join(app, `share/licenses/${APP_ID}/NOTICE`)),
  'NOTICE installed under share/licenses',
);

if (failures.length > 0) {
  console.error(`assert-flatpak: ${failures.length} check(s) failed`);
  process.exit(1);
}
console.log('assert-flatpak: all checks passed');
