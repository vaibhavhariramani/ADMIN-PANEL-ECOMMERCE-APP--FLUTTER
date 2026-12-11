process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
const admin = require(process.env.SHOP_REPO + '/functions/node_modules/firebase-admin');
admin.initializeApp({ projectId: 'demo-ecom' });
(async () => {
  const auth = admin.auth(), db = admin.firestore();
  const mk = async (email, claims, name) => {
    const u = await auth.createUser({ email, password: 'demo1234', displayName: name });
    if (claims) await auth.setCustomUserClaims(u.uid, claims);
    return u.uid;
  };
  await mk('owner@example.com', { admin: true }, 'Owner');
  await mk('cashier@example.com', { staff: true }, 'Cashier');
  const alice = await mk('alice@example.com', null, 'Alice');
  await db.doc('ClubCards/ECM000000000123').set({ uid: alice, points: 0, convertedPoints: 0, vouchers: [], tier: 'gold' });
  await db.doc('ClubCards/ECM000000000456').set({ uid: 'bob', points: 0, convertedPoints: 0, vouchers: [] });
  await db.doc(`Users/${alice}`).set({ clubCardId: 'ECM000000000123', name: 'Alice' });
  await db.doc('Products/8901234567890').set({ name: 'Basmati Rice 1kg', mrp: 120, selling: 100, price: 80, quantity: '1 kg', category: 'Grocery', tierPrices: { gold: 90 } });
  console.log('seeded');
})().catch((e) => { console.error(e); process.exit(1); });
