// Seeds the local Firebase Emulator Suite with sample store data so the admin
// panel has something to show. It only talks to localhost emulators and never
// touches a real Firebase project.
//
//   firebase emulators:start --project demo-ecom
//   node tool/seed/seed_emulator.mjs
//
// Then sign in to the app with admin@example.com / admin123.

import { readFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const project = process.env.PROJECT_ID ?? 'demo-ecom';
const bucket = `${project}.appspot.com`;
const firestore = `http://127.0.0.1:8080/v1/projects/${project}/databases/(default)/documents`;
const authUrl = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const storage = 'http://127.0.0.1:9199';
const images = join(dirname(fileURLToPath(import.meta.url)), 'images');
const owner = { Authorization: 'Bearer owner' };

function toValue(v) {
  if (v === null || v === undefined) return { nullValue: null };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(toValue) } };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') {
    return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  }
  if (typeof v === 'object') {
    return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, toValue(x)])) } };
  }
  return { stringValue: String(v) };
}

async function check(res, what) {
  if (!res.ok) throw new Error(`${what}: ${res.status} ${await res.text()}`);
  return res.json();
}

async function setDoc(collection, id, data) {
  const fields = Object.fromEntries(Object.entries(data).map(([k, v]) => [k, toValue(v)]));
  const res = await fetch(`${firestore}/${collection}/${id}`, {
    method: 'PATCH',
    headers: { ...owner, 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields }),
  });
  await check(res, `write ${collection}/${id}`);
}

async function upload(file, path) {
  const body = await readFile(join(images, file));
  const res = await fetch(
    `${storage}/upload/storage/v1/b/${bucket}/o?uploadType=media&name=${encodeURIComponent(path)}`,
    { method: 'POST', headers: { ...owner, 'Content-Type': 'image/png' }, body },
  );
  await check(res, `upload ${path}`);
  return `${storage}/v0/b/${bucket}/o/${encodeURIComponent(path)}?alt=media`;
}

async function createUser(email, password) {
  const res = await fetch(`${authUrl}/accounts:signUp?key=demo`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password, returnSecureToken: true }),
  });
  const json = await res.json();
  if (json.localId) return json.localId;
  if (json.error?.message === 'EMAIL_EXISTS') {
    const r = await fetch(`${authUrl}/accounts:signInWithPassword?key=demo`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    });
    return (await check(r, `sign in ${email}`)).localId;
  }
  throw new Error(`create ${email}: ${JSON.stringify(json)}`);
}

const adminUid = await createUser('admin@example.com', 'admin123');
await setDoc('Admins', adminUid, { email: 'admin@example.com' });

const regions = [
  ['r1', 'Bengaluru', 'Indiranagar', 30, '560038'],
  ['r2', 'Bengaluru', 'Koramangala', 30, '560034'],
  ['r3', 'Bengaluru', 'Whitefield', 50, '560066'],
  ['r4', 'Mysuru', 'Vijayanagar', 40, '570017'],
];
for (const [id, city, region, delivery, pincode] of regions) {
  await setDoc('Regions', id, { city, region, delivery, pincode });
}

for (const n of [1, 2, 3]) {
  await setDoc('Banners', `b${n}`, { screen: 'slide', image: await upload(`banner_${n}.png`, `banners/banner_${n}.png`) });
}

const categories = [
  ['fruits', 'Fruits & Vegetables', 1, [['Fresh Fruits', 'fruits'], ['Fresh Vegetables', 'fruits']]],
  ['dairy', 'Dairy & Bakery', 2, [['Milk', 'dairy'], ['Bread', 'dairy'], ['Eggs', 'dairy']]],
  ['staples', 'Staples', 3, [['Rice', 'staples'], ['Cooking Oil', 'staples']]],
  ['beverages', 'Beverages', 4, [['Tea & Coffee', 'beverages']]],
];
for (const [id, name, index, subs] of categories) {
  const icon = await upload(`icon_${id}.png`, `icon/${id}.png`);
  const tags = subs.map(([n]) => ({ name: n, image: icon }));
  for (const t of tags) await setDoc('Tags', t.name.toLowerCase().replace(/\W+/g, '-'), t);
  await setDoc('Category', id, {
    name, tag: name, index, icon, tags,
    image: await upload(`category_${id}.png`, `category/${id}.png`),
  });
}

const keywords = (name) => [...new Set(name.toLowerCase().split(/\s+/).flatMap((w) => [...w].map((_, i) => w.slice(0, i + 1))))];
const allPins = regions.map((r) => r[4]);
const products = [
  ['apples', 'Shimla Apples', 'Crisp, sweet hill-grown apples', '1 kg', 220, 150, 180, 'Fruits & Vegetables', 'Fresh Fruits'],
  ['bananas', 'Robusta Bananas', 'Ripe bananas, 12 pieces', '12 pcs', 70, 40, 55, 'Fruits & Vegetables', 'Fresh Fruits'],
  ['tomatoes', 'Tomatoes', 'Farm-fresh red tomatoes', '1 kg', 60, 30, 42, 'Fruits & Vegetables', 'Fresh Vegetables'],
  ['onions', 'Red Onions', 'Everyday cooking onions', '1 kg', 50, 28, 38, 'Fruits & Vegetables', 'Fresh Vegetables'],
  ['milk', 'Toned Milk', 'Pasteurised toned milk', '1 L', 58, 50, 54, 'Dairy & Bakery', 'Milk'],
  ['bread', 'Whole Wheat Bread', 'Soft whole wheat loaf', '400 g', 50, 35, 45, 'Dairy & Bakery', 'Bread'],
  ['eggs', 'Farm Eggs', 'Brown eggs, tray of 12', '12 pcs', 96, 70, 84, 'Dairy & Bakery', 'Eggs'],
  ['rice', 'Basmati Rice', 'Long grain aged basmati', '5 kg', 650, 480, 560, 'Staples', 'Rice'],
  ['oil', 'Sunflower Oil', 'Refined sunflower oil', '1 L', 180, 140, 155, 'Staples', 'Cooking Oil'],
  ['tea', 'Assam Tea', 'Strong CTC leaf tea', '500 g', 280, 190, 240, 'Beverages', 'Tea & Coffee'],
];
// Barcodes for counter billing, and a Gold-customer price on rice.
const tierPrices = { rice: { gold: 520 } };
for (const [i, [id, name, description, quantity, mrp, price, selling, category, tag]] of products.entries()) {
  await setDoc('Products', id, {
    name, description, quantity, mrp, price, selling,
    barcode: `89000000000${String(i + 10)}`, tierPrices: tierPrices[id] ?? {},
    image: await upload(`product_${id}.png`, `products/${id}.png`),
    category: [category], tags: [tag], pincode: allPins, search: keywords(name),
  });
}

const staff = [
  ['ravi', 'Ravi Kumar', 'ravi@example.com', '9800000001', 'KA01AB1234', 'DL-0420110012345'],
  ['sana', 'Sana Ali', 'sana@example.com', '9800000002', 'KA03CD5678', 'DL-0420150067890'],
  ['arjun', 'Arjun Mehta', 'arjun@example.com', '9800000003', 'KA05EF9012', 'DL-0420180054321'],
];
const staffIds = {};
for (const [key, name, mail, phone, no, licence] of staff) {
  const uid = await createUser(mail, `staff-${key}-demo`);
  staffIds[key] = { uid, name, phone };
  await setDoc('Employee', uid, {
    name, mail, phone, no, licence, role: 'Delivery Partner', adharNO: '',
    image: await upload(`staff_${key}.png`, `employee/${key}.png`),
  });
}

const customers = [
  ['c1', 'Priya Sharma', '9900000001', 'Indiranagar', '560038'],
  ['c2', 'Rahul Verma', '9900000002', 'Koramangala', '560034'],
  ['c3', 'Ananya Iyer', '9900000003', 'Whitefield', '560066'],
  ['c4', 'Mohammed Irfan', '9900000004', 'Indiranagar', '560038'],
  ['c5', 'Kavya Reddy', '9900000005', 'Vijayanagar', '570017'],
  ['c6', 'Vikram Singh', '9900000006', 'Koramangala', '560034'],
];
for (const [id, name, number, region, pincode] of customers) {
  await setDoc('Users', id, { name, number, region, pincode, profile: '', token: '' });
}

// Club cards, as the customer app creates them; Priya is a Gold customer.
await setDoc('ClubCards', 'ECOM000000000001', { uid: 'c1', points: 0, convertedPoints: 0, vouchers: [], tier: 'gold' });
await setDoc('ClubCards', 'ECOM000000000002', { uid: 'c2', points: 0, convertedPoints: 0, vouchers: [] });

const byId = Object.fromEntries(products.map((p) => [p[0], p]));
const productImage = (id) => `${storage}/v0/b/${bucket}/o/${encodeURIComponent(`products/${id}.png`)}?alt=media`;
const now = Date.UTC(2026, 11, 9, 10, 0) * 1000;
const orders = [
  ['c1', 'Order Placed', [['apples', 2], ['milk', 3]], null, 0.2],
  ['c2', 'Order Placed', [['rice', 1], ['oil', 2]], null, 1.5],
  ['c3', 'Order Accepted', [['bread', 1], ['eggs', 1], ['milk', 2]], null, 3],
  ['c4', 'Order PickedUp', [['tomatoes', 2], ['onions', 2], ['bananas', 1]], 'ravi', 5],
  ['c5', 'Order Completed', [['tea', 1], ['milk', 4]], 'sana', 26],
  ['c6', 'Order Completed', [['rice', 1], ['apples', 1]], 'arjun', 30],
  ['c1', 'Order Completed', [['eggs', 2], ['bread', 2]], 'ravi', 50],
  ['c2', 'Order Cancelled', [['oil', 1]], null, 70],
];
let n = 0;
for (const [cid, status, lines, boy, hoursAgo] of orders) {
  n += 1;
  const c = customers.find((x) => x[0] === cid);
  const region = regions.find((r) => r[4] === c[4]);
  const booking = now - Math.round(hoursAgo * 3600 * 1e6);
  const id = `o${n}`;
  let sub = 0;
  let saving = 0;
  for (const [pid, pieces] of lines) {
    const p = byId[pid];
    const total = p[6] * pieces;
    sub += total;
    saving += (p[4] - p[6]) * pieces;
    await setDoc('Items', `${id}-${pid}`, {
      orderID: id, name: p[1], description: p[2], quantity: p[3],
      price: p[6], pieces, total, image: productImage(pid),
    });
  }
  const order = {
    booking, status, name: c[1], phone: c[2], pincode: c[4],
    address: `${10 + n}, ${n * 3} Cross, ${c[3]}, ${region[1]} ${c[4]}`,
    sub, delivery: region[3], saving, total: sub + region[3],
    image: productImage(lines[0][0]),
  };
  if (boy) Object.assign(order, { deliveryBoy: staffIds[boy].uid, boyName: staffIds[boy].name, boyPhone: staffIds[boy].phone });
  await setDoc('Orders', id, order);
}

console.log('Seeded emulator. Sign in with admin@example.com / admin123');
console.log('Counter billing: rice barcode 8900000000017, club cards ECOM000000000001 (Gold) and ECOM000000000002.');
