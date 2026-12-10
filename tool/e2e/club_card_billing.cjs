const open = require('./open_app.cjs');
const S = (p, n) => p.screenshot({ path: `g-${n}.png` });
const scan = async (p, code) => { await p.keyboard.type(code, { delay: 8 }); await p.keyboard.press('Enter'); await p.waitForTimeout(2500); };
(async () => {
  const { b, p } = await open();
  await p.getByRole('textbox', { name: 'Email' }).click(); await p.waitForTimeout(300);
  await p.keyboard.type('admin@example.com', { delay: 10 });
  await p.getByRole('textbox', { name: 'Password' }).click(); await p.waitForTimeout(300);
  await p.keyboard.type('admin123', { delay: 10 }); await p.waitForTimeout(300);
  await p.keyboard.press('Enter'); await p.waitForTimeout(6000);
  await S(p, 1);
  await p.getByText('New bill').first().click(); await p.waitForTimeout(3000);
  // 1. Gold card, nothing focused; rice twice (once via the barcode box).
  await p.mouse.click(1200, 600);
  await scan(p, '8900000000017');
  await p.mouse.click(1200, 600);
  await scan(p, 'ECOM000000000001');
  await p.getByRole('textbox', { name: /barcode or club card/ }).click(); await p.waitForTimeout(300);
  await scan(p, '8900000000017');
  await S(p, 2);
  await p.getByRole('button', { name: /checkout/ }).click(); await p.waitForTimeout(5000);
  await S(p, 3);
  await p.getByRole('button', { name: 'Back' }).click(); await p.waitForTimeout(1500);
  // 2. Card without a category, scanned into the phone box; pick Platinum.
  await p.mouse.click(1200, 600);
  await scan(p, '8900000000017');
  await p.getByRole('textbox', { name: /phone/ }).click(); await p.waitForTimeout(300);
  await p.keyboard.type('9900000002', { delay: 10 });
  await scan(p, 'ecom000000000002');
  await p.getByRole('button', { name: /Regular|Customer category/ }).first().click(); await p.waitForTimeout(1000);
  await p.getByRole('menuitem', { name: 'Platinum' }).click(); await p.waitForTimeout(1000);
  await S(p, 4);
  await p.getByRole('button', { name: /checkout/ }).click(); await p.waitForTimeout(5000);
  await S(p, 5);
  await b.close();
})();
