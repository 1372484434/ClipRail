import { execFileSync } from 'node:child_process';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { recommendedSystem } from '../../website/platform.mjs';

const cases = [
  ['Mac Safari', { platform: 'MacIntel', userAgent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)' }, 'mac'],
  ['Mac client hints', { userAgentData: { platform: 'macOS' } }, 'mac'],
  ['Windows desktop', { userAgent: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' }, 'windows'],
  ['Windows touch device', { platform: 'Win32', maxTouchPoints: 10 }, 'windows'],
  ['Windows client hints', { userAgentData: { platform: 'Windows', mobile: false } }, 'windows'],
  ['iPad desktop mode', { platform: 'MacIntel', userAgent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15)', maxTouchPoints: 5 }, null],
  ['iPhone', { userAgent: 'iPhone; CPU iPhone OS 18 like Mac OS X' }, null],
  ['Android', { userAgent: 'Linux; Android 15; Mobile' }, null],
  ['Mobile client hints', { userAgentData: {platform: 'Windows', mobile: true} }, null],
  ['ChromeOS', { userAgent: 'X11; CrOS x86_64' }, null],
  ['Linux desktop', { platform: 'Linux x86_64' }, null],
  ['Unknown device', {}, null],
];
for (const [name, browser, expected] of cases) {
  test(name, () => assert.equal(recommendedSystem(browser), expected));
}

const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const html = read('../../website/index.html');
const site = read('../../website/site.js');
const version = '0.2.0';

test('the browser can parse the complete site script as a module', () => {
  execFileSync(process.execPath, ['--input-type=module', '--check'], { input: site });
});

test('both current installers have direct, same-site links even without JavaScript', () => {
  const anchors = html.match(/<a\b[^>]*\sdownload\b[^>]*>/g) || [];
  assert.equal(anchors.length, 2);
  for (const [id, file] of [
    ['mac', 'ClipRail-' + version + '.dmg'],
    ['windows', 'ClipRail-Windows-' + version + '.zip']
  ]) {
    const anchor = anchors.find(tag => tag.includes('id="' + id + '"'));
    assert.ok(anchor, 'missing ' + id + ' download');
    assert.equal(anchor.match(/\shref="([^"]+)"/)?.[1], 'files/' + file);
  }
  assert.ok(site.includes('files/SHA256SUMS.txt'));
});

test('the page and guide use the current app release', () => {
  const info = read('../../App/Info.plist');
  assert.equal(info.match(/<key>CFBundleShortVersionString<\/key>\s*<string>([^<]+)<\/string>/)?.[1], version);
  assert.equal(html.match(/data-version="([^"]+)"/)?.[1], version);
  assert.ok(html.includes('<script type="module" src="site.js"></script>'));
  assert.ok(html.match(/id="requirements">([^<]+)/)?.[1].includes('v' + version));
  assert.ok(site.includes('document.documentElement.dataset.version'));
  assert.doesNotMatch(html + site, /\b0\.1\.0\b/);
});

test('both languages describe distinct app signing states and note shortcuts', () => {
  for (const text of ['未经 Apple 公证', 'not notarized by Apple', '开发版未签名', 'preview is unsigned',
    '⌃⌥N', '⌘↩', 'Ctrl + Alt + Shift + N', 'Ctrl + Enter', 'Ctrl + Alt + N',
    '关联选中的苹果备忘录', 'Link selected Apple Note', '关联记事本文件', 'Link a Notepad file',
    '按步骤分享', 'Share in steps']) {
    assert.ok(site.includes(text), 'missing guide text: ' + text);
  }
});
