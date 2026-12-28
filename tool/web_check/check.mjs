// Opens the built site in Chrome, signed out, and photographs it: the bare
// wall, the opening, the sign-in screen.
//   node tool/web_check/check.mjs <url> <output folder>
import { chromium } from 'playwright-core';
import { mkdirSync, writeFileSync } from 'node:fs';

const [url, out] = process.argv.slice(2);
mkdirSync(out, { recursive: true });
const browser = await chromium.launch({ channel: 'chrome' });
let failed = false;
for (const { name, width = 390, height = 844, slow = 1, colorScheme = 'light' } of [
  { name: 'tel' },
  { name: 'pc-sombre-lent', width: 1200, height: 760, slow: 4, colorScheme: 'dark' },
]) {
  const context = await browser.newContext({ viewport: { width, height }, colorScheme });
  await context.addInitScript(() => {
    const start = performance.now();
    window.addEventListener('flutter-first-frame', () => { window.firstFrame ??= Math.round(performance.now() - start); });
  });
  const page = await context.newPage(), errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
  const cdp = await context.newCDPSession(page);
  await cdp.send('Emulation.setCPUThrottlingRate', { rate: slow });
  await page.goto(url, { waitUntil: 'commit' });
  await page.waitForFunction(() => window.firstFrame !== undefined, null, { timeout: 90000 }).catch(() => {});
  const firstFrame = await page.evaluate(() => window.firstFrame);
  for (const [i, wait] of [0, 700, 900, 5000].entries()) {
    await page.waitForTimeout(wait);
    writeFileSync(`${out}/web-${name}-${i}.png`, await page.screenshot());
  }
  console.log(`WEB ${name} firstFrame=${firstFrame} errors=${JSON.stringify(errors.slice(0, 6))}`);
  if (firstFrame === undefined) failed = true;
  await context.close();
}
await browser.close();
process.exit(failed ? 1 : 0);
