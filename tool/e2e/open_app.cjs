const { chromium } = require('playwright');
const fs = require('fs');
const FB = require('path').join(__dirname, 'node_modules/firebase/');
const who = process.argv[2] || 'owner';
module.exports = async function open() {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 1280, height: 900 } });
  await ctx.route(/gstatic\.com\/firebasejs\/[^/]+\/(.+\.js)$/, (r) => {
    const f = r.request().url().match(/firebasejs\/[^/]+\/([^?]+)/)[1];
    r.fulfill({ status: 200, contentType: 'application/javascript', body: fs.readFileSync(FB + f) });
  });
  await ctx.route(/fonts\.(gstatic|googleapis)\.com/, (r) => r.abort());
  const p = await ctx.newPage();
  p.on('console', (m) => { if (/error|exception|denied/i.test(m.text())) console.log('console:', m.text().slice(0, 300)); });
  p.on('pageerror', (e) => console.log('pageerror', e.message.slice(0, 300)));
  await p.goto('http://127.0.0.1:8090/');
  await p.waitForTimeout(8000);
  await p.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await p.waitForTimeout(800);
  return { b, p };
};
if (require.main === module) (async () => {
  const { b, p } = await module.exports();
  await p.screenshot({ path: 'shot-0.png' });
  await b.close();
})();
