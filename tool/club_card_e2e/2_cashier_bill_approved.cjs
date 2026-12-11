const open = require('./open_app.cjs');
const S = (p, n) => p.screenshot({ path: `flow2-${n}.png` });
const scan = async (p, code) => { await p.keyboard.type(code, { delay: 8 }); await p.keyboard.press('Enter'); await p.waitForTimeout(2500); };
async function login(p, email) {
  await p.getByRole('textbox', { name: 'Email' }).click();
  await p.keyboard.type(email, { delay: 10 });
  await p.getByRole('textbox', { name: 'Password' }).click();
  await p.waitForTimeout(300);
  await p.keyboard.type('demo1234', { delay: 10 });
  await p.waitForTimeout(300);
  await p.getByRole('button', { name: 'Sign in' }).click();
  await p.waitForTimeout(6000);
}
(async () => {
  let { b, p } = await open();
  await login(p, 'cashier@example.com');
  await S(p, 1);
  await p.getByText('New bill').first().click();
  await p.waitForTimeout(3000);
  await p.mouse.click(1200, 500);
  await scan(p, '8901234567890');
  // The cashier typed the phone, then scanned the card into the phone box.
  await p.getByRole('textbox', { name: /phone/ }).click();
  await p.waitForTimeout(300);
  await p.keyboard.type('9876543210', { delay: 10 });
  await scan(p, 'ECM000000000123');
  await S(p, 2);
  await p.getByRole('button', { name: /Send for approval/ }).click();
  await p.waitForTimeout(4000);
  await S(p, 3);
  await b.close();
  ({ b, p } = await open());
  await login(p, 'owner@example.com');
  await p.getByText('Bills').first().click();
  await p.waitForTimeout(4000);
  await S(p, 4);
  await p.getByText(/Cashier/).first().click();
  await p.waitForTimeout(4000);
  await S(p, 5);
  await p.getByRole('button', { name: /Approve/ }).click();
  await p.waitForTimeout(8000);
  await S(p, 6);
  require('fs').writeFileSync('flow2-bills.txt', await p.locator('body').ariaSnapshot());
  await b.close();
})();
