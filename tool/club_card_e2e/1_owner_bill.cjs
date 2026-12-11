const open = require('./open_app.cjs');
const email = process.argv[2] || 'owner@example.com';
const S = (p, n) => p.screenshot({ path: `flow-${n}.png` });
const scan = async (p, code) => { await p.keyboard.type(code, { delay: 8 }); await p.keyboard.press('Enter'); await p.waitForTimeout(2500); };
(async () => {
  const { b, p } = await open();
  await p.getByRole('textbox', { name: 'Email' }).click();
  await p.keyboard.type(email, { delay: 10 });
  await p.getByRole('textbox', { name: 'Password' }).click();
  await p.waitForTimeout(300);
  await p.keyboard.type('demo1234', { delay: 10 });
  await p.waitForTimeout(300);
  await p.getByRole('button', { name: 'Sign in' }).click();
  await p.waitForTimeout(6000);
  await S(p, 1);
  await p.getByText('New bill').first().click();
  await p.waitForTimeout(3000);
  // Nothing focused: the USB scanner path through the key handler.
  await p.mouse.click(1200, 500);
  await scan(p, '8901234567890');
  await S(p, 2);
  // Club card QR from the scanner.
  await p.mouse.click(1200, 500);
  await scan(p, 'ECM000000000123');
  await S(p, 3);
  // Scanner into the focused barcode box.
  await p.getByRole('textbox', { name: /barcode or club card/ }).click();
  await scan(p, '8901234567890');
  await S(p, 4);
  await p.getByRole('button', { name: /Checkout/ }).click();
  await p.waitForTimeout(8000);
  await S(p, 5);
  require('fs').writeFileSync('flow-text.txt', await p.locator('flt-semantics-host').innerText().catch(() => ''));
  await b.close();
})();
