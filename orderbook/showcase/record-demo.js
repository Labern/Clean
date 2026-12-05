// Films the trading page for the showcase: a stock's history, an order placed by hand, a flash crash.
const { chromium } = require('playwright');
(async () => {
  const [url, dir] = process.argv.slice(2);
  const browser = await chromium.launch();
  const context = await browser.newContext({ viewport: { width: 1600, height: 900 }, recordVideo: { dir, size: { width: 1600, height: 900 } } });
  const page = await context.newPage();
  const pause = ms => page.waitForTimeout(ms);
  await page.goto(url); await pause(800);
  await page.click('#scenarios button[data-v=calm]'); await pause(2000);
  await page.click('#interval button[data-v="86400"]'); await pause(1200);
  for (const s of ['MIS', 'BIG', 'RAN']) { await page.click(`.tab[data-v=${s}]`); await pause(1400); }
  await page.click('#interval button[data-v="3600"]'); await pause(1200);
  await page.click('.tab[data-v=PEN]'); await pause(800);
  const shown = await page.inputValue('#price');
  await page.click('#quantity', { clickCount: 3 }); await page.keyboard.type('250', { delay: 80 });
  await page.click('#price', { clickCount: 3 }); await page.keyboard.type((parseFloat(shown) - 0.2).toFixed(2), { delay: 80 });
  await page.click('#buy'); await pause(1500);
  await page.click('#type button[data-v=market]'); await page.click('#buy'); await pause(1800);
  await page.click('#type button[data-v=limit]');
  await page.click('.tab[data-v=RAN]'); await page.click('#interval button[data-v="5"]'); await pause(2500);
  await page.click('#scenarios button[data-v=crash]'); await pause(26000);
  await page.click('#scenarios button[data-v=off]'); await pause(500);
  await context.close(); await browser.close();
})();
