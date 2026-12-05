// Renders the guide to a PDF.   node guide/pdf.js            the full guide, with every listing
//                                node guide/pdf.js --short    the lessons only
// Needs Playwright's Chromium.
const { chromium } = require('playwright');
const path = require('path');

const short = process.argv.includes('--short');

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto('file://' + path.join(__dirname, 'index.html'));
  await page.evaluate(() => document.querySelectorAll('details').forEach(d => { d.open = true; }));
  if (short) await page.evaluate(() => document.body.classList.add('short'));
  await page.evaluate(() => window.paperBooks && window.paperBooks());
  await page.pdf({
    path: path.join(__dirname, short ? 'OrderBook-Guide-Short.pdf' : 'OrderBook-Guide.pdf'),
    format: 'A4',
    printBackground: true,
    displayHeaderFooter: true,
    headerTemplate: '<span></span>',
    footerTemplate: '<div style="width:100%;font:8px Helvetica;color:#8E8E8E;padding:0 13mm;display:flex;justify-content:space-between"><span>OrderBook();</span><span><span class="pageNumber"></span> / <span class="totalPages"></span></span></div>',
    margin: { top: '14mm', bottom: '16mm', left: '13mm', right: '13mm' },
  });
  await browser.close();
})();
