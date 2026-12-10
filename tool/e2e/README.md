# Counter billing end-to-end check

Drives the web build against the emulators in headless Chromium, typing codes
and Enter the way a USB barcode scanner does.

```bash
flutter build web --dart-define=USE_FIREBASE_EMULATOR=true
firebase emulators:start --project demo-ecom &
node tool/seed/seed_emulator.mjs
(cd build/web && python3 -m http.server 8090 &)
cd tool/e2e && npm init -y >/dev/null && npm i firebase playwright
node club_card_billing.cjs
```

Expected in Firestore afterwards: `ClubCards/ECOM000000000001` is Gold with
1040 points (2 × rice at the Gold price of ₹520), and `ECOM000000000002` is
Platinum with 560 points; each has one `PointsLedger` entry per sale, and both
sales are in `Sales` with `cardId` and `points`.
