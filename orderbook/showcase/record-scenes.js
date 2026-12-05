// Plays scenes.html from start to finish and films it at 1920 x 1080.
const { chromium } = require('playwright');
(async () => {
  const [file, dir] = process.argv.slice(2);
  const browser = await chromium.launch();
  const context = await browser.newContext({ viewport: { width: 1920, height: 1080 }, recordVideo: { dir, size: { width: 1920, height: 1080 } } });
  const page = await context.newPage();
  await page.goto('file://' + file);
  await page.waitForTimeout(600);
  await page.evaluate(() => window.START());
  await page.waitForFunction(() => window.DONE === true, null, { timeout: 0, polling: 500 });
  await page.waitForTimeout(400);
  await context.close(); await browser.close();
})();
