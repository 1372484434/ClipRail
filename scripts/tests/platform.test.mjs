import { test } from 'node:test';
import assert from 'node:assert/strict';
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
