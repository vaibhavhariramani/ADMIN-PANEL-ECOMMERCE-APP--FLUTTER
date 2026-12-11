const open = require('./open_app.cjs');
const scan = async (p, code) => { await p.keyboard.type(code, { delay: 8 }); await p.keyboard.press('Enter'); await p.waitForTimeout(2500); };
(async () => {
  const { b, p } = await open();
  await p.getByRole('textbox', { name: 'Email' }).click(); await p.waitForTimeout(300);
  await p.keyboard.type('owner@example.com', { delay: 10 });
  await p.getByRole('textbox', { name: 'Password' }).click(); await p.waitForTimeout(300);
  await p.keyboard.type('demo1234', { delay: 10 }); await p.waitForTimeout(300);
  await p.getByRole('button', { name: 'Sign in' }).click(); await p.waitForTimeout(6000);
  await p.getByText('New bill').first().click(); await p.waitForTimeout(3000);
  await p.mouse.click(1200, 500);
  await scan(p, 'ecm000000000456');   // Caps Lock on: lower case
  await p.mouse.click(1200, 500);
  await scan(p, '8901234567890');
  await p.screenshot({ path: 'flow3-0.png' }); await p.getByRole('button', { name: /Regular|Customer category/ }).first().click(); await p.waitForTimeout(1000); require('fs').writeFileSync('flow3.txt', await p.locator('body').ariaSnapshot());
  await p.getByRole('menuitem', { name: 'Platinum' }).click(); await p.waitForTimeout(1500);
  await p.screenshot({ path: 'flow3-1.png' });
  await p.getByRole('button', { name: /Checkout/ }).click(); await p.waitForTimeout(8000);
  await b.close();
})();
