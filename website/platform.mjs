// A recommendation only. The two download links also work with JavaScript off.
export function recommendedSystem({ userAgentData, userAgent = '', platform = '', maxTouchPoints = 0 }) {
  const hint = userAgentData?.platform || '';
  if (userAgentData?.mobile || /iPad|iPhone|iPod|Android|Windows Phone|Mobile|CrOS/i.test(userAgent)) return null;
  // iPadOS in desktop mode can report both Macintosh and MacIntel.
  if (maxTouchPoints > 1 && /Mac/i.test(hint + platform + userAgent)) return null;
  if (hint) {
    if (/^Windows$/i.test(hint)) return 'windows';
    if (/^macOS$/i.test(hint)) return 'mac';
    return null;
  }
  if (/Windows NT/i.test(userAgent)) return 'windows';
  if (/Macintosh/i.test(userAgent)) return 'mac';
  if (/Linux|X11/i.test(userAgent)) return null;
  if (/^Win(32|64|dows)$/i.test(platform)) return 'windows';
  if (/^Mac(Intel|PPC|68K)?$/i.test(platform)) return 'mac';
  return null;
}
