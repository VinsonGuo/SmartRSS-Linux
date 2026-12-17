#!/usr/bin/env node
// SPDX-License-Identifier: MIT
//
// Assert the structure of a built SmartRSS AppImage: extract it and check
// the desktop entry (Wayland app-id match), metainfo, icons, Gear Lever
// update info (file + runtime section), the assets symlink and the binary.
//
// Usage: node tools/assert-appimage.mjs <AppImage> [expected-upd-info]

import {execFileSync} from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const APP_ID = 'com.vinsonguo.flutter_rss_reader';
const [appimageArg, expectedUpdInfo] = process.argv.slice(2);
const appimage = appimageArg ? path.resolve(appimageArg) : appimageArg;
if (!appimage) {
  console.error('usage: assert-appimage.mjs <AppImage> [expected-upd-info]');
  process.exit(2);
}

const failures = [];
function check(ok, label) {
  console.log(`${ok ? 'ok' : 'FAIL'}  ${label}`);
  if (!ok) failures.push(label);
}

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'smartrss-assert-'));
try {
  execFileSync(appimage, ['--appimage-extract'], {cwd: tmp, stdio: 'pipe'});
} catch (error) {
  console.error(`assert-appimage: extraction failed: ${error.message}`);
  process.exit(1);
}
const root = path.join(tmp, 'squashfs-root');
const read = (rel) => {
  const p = path.join(root, rel);
  return fs.existsSync(p) ? fs.readFileSync(p, 'utf8') : '';
};
const isExec = (rel) => {
  try {
    fs.accessSync(path.join(root, rel), fs.constants.X_OK);
    return true;
  } catch {
    return false;
  }
};

// Desktop entry: filename must be <app-id>.desktop so Wayland compositors
// match the binary's baked-in application-id to this entry (and its Icon).
const desktop = read(`${APP_ID}.desktop`);
check(desktop.includes(`StartupWMClass=${APP_ID}`), 'desktop StartupWMClass matches app-id');
check(desktop.includes(`Icon=${APP_ID}`), 'desktop Icon names the app-id icon');
check(/^Exec=smartrss$/m.test(desktop), 'desktop Exec is smartrss');

const metainfo = read(`usr/share/metainfo/${APP_ID}.metainfo.xml`);
check(metainfo.includes(`<id>${APP_ID}</id>`), 'metainfo id matches app-id');
check(
  metainfo.includes(`<launchable type="desktop-id">${APP_ID}.desktop</launchable>`),
  'metainfo launchable matches desktop file',
);

check(
  fs.existsSync(path.join(root, `usr/share/icons/hicolor/512x512/apps/${APP_ID}.png`)),
  'hicolor 512 icon present',
);
check(isExec('AppRun'), 'AppRun is executable');
check(isExec('smartrss'), 'smartrss binary is executable');
check(fs.existsSync(path.join(root, 'lib/libflutter_linux_gtk.so')), 'Flutter engine library present');
check(
  fs.existsSync(path.join(root, 'lib/libayatana-appindicator3.so.1')),
  'libayatana-appindicator3 bundled (tray plugin hard-links it)',
);
check(
  fs.existsSync(path.join(root, 'lib/libdbusmenu-glib.so.4')),
  'libdbusmenu-glib bundled (tray plugin hard-links it)',
);
check(
  fs.existsSync(path.join(root, 'lib/libpulse.so.0')),
  'libpulse bundled (audio stack is not on minimal desktops)',
);
check(
  fs.existsSync(path.join(root, 'lib/libgtk-3.so.0')),
  'GTK3 bundled from the build-host ldd closure',
);
check(
  fs.existsSync(path.join(root, 'lib/libEGL.so.1')),
  'libEGL bundled (Flutter dlopens it at runtime)',
);
check(
  fs.existsSync(path.join(root, 'lib/libGLESv2.so.2')),
  'libGLESv2 bundled (Flutter dlopens it at runtime)',
);

// assets symlink bridges the binary's relative icon lookup.
const assetsTarget = path.join(root, 'data/flutter_assets/assets/images/icon.png');
check(fs.existsSync(assetsTarget), 'assets symlink resolves to flutter_assets icon');

if (expectedUpdInfo) {
  const updFile = read('.upd_info').trim();
  check(updFile === expectedUpdInfo, `.upd_info file is ${JSON.stringify(expectedUpdInfo)}`);
  let embedded = '';
  try {
    embedded = execFileSync(appimage, ['--appimage-updateinfo'], {encoding: 'utf8'}).trim();
  } catch {
    embedded = execFileSync('readelf', ['--string-dump=.upd_info', '--wide', appimage], {
      encoding: 'utf8',
    });
  }
  check(embedded.includes(expectedUpdInfo), 'runtime .upd_info section embeds update info');
}

const size = fs.statSync(appimage).size;
check(size > 10 * 1024 * 1024 && size < 400 * 1024 * 1024, `AppImage size sane (${size} bytes)`);

if (failures.length > 0) {
  console.error(`assert-appimage: ${failures.length} check(s) failed`);
  process.exit(1);
}
console.log('assert-appimage: all checks passed');
