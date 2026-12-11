process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
const admin = require(process.env.SHOP_REPO + '/functions/node_modules/firebase-admin');
admin.initializeApp({ projectId: 'demo-ecom' });
(async () => {
  const db = admin.firestore();
  const out = {};
  for (const id of ['ECM000000000123', 'ECM000000000456']) out[id] = (await db.doc(`ClubCards/${id}`).get()).data();
  out.orders = (await db.collection('OfflineOrders').get()).docs.map((d) => { const m = d.data(); return { id: d.id, total: m.total, tier: m.tier, cardId: m.cardId, pointsDue: m.pointsDue, pointsAwarded: m.pointsAwarded }; });
  out.requests = (await db.collection('InvoiceRequests').get()).docs.map((d) => ({ id: d.id, cardId: d.data().cardId, status: d.data().status }));
  console.log(JSON.stringify(out, null, 1));
})();
