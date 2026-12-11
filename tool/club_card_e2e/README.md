# Club card end-to-end check

Drives the admin panel's web build in a headless browser against the Firebase
emulators (demo project `demo-ecom`, so nothing touches live data). A USB/QR
scanner is simulated by typing a code and pressing Enter, as real scanners do.

What it checks:

1. `1_owner_bill.cjs`: a super admin scans an item and a club card QR with
   nothing focused, then into the barcode box. The card's category (Gold)
   reprices the bill, checkout saves the card on the sale and adds 1 point per
   rupee to the card.
2. `2_cashier_bill_approved.cjs`: an employee scans the card into the phone
   box by mistake (it is moved out of the phone number), sends the bill for
   approval, and the owner approves it; the points land then.
3. `3_category_saved_to_card.cjs`: a card without a category is scanned in
   lower case; the owner picks Platinum and it is saved on the card.

`check.cjs` prints the cards, sales and approval requests afterwards.

## Run

```bash
export SHOP_REPO=/path/to/ECM-Ecommerce-App          # rules + loyalty functions
(cd "$SHOP_REPO/functions" && npm ci)
cd tool/club_card_e2e
npm init -y >/dev/null && npm i firebase@12 playwright
ln -sfn "$SHOP_REPO/functions" functions
# Rules for the emulator: the shop rules plus staff access to the admin
# panel's own collections (their live rules are not in either repo yet).
python3 make_rules.py "$SHOP_REPO/firestore.rules" > e2e.rules
(cd ../.. && flutter build web --no-web-resources-cdn \
  --dart-define=USE_FIREBASE_EMULATOR=true -o tool/club_card_e2e/web)
firebase emulators:start --project demo-ecom &
(cd web && python3 -m http.server 8090 &)
node seed.cjs && node 1_owner_bill.cjs && node 2_cashier_bill_approved.cjs \
  && node 3_category_saved_to_card.cjs && node check.cjs
```

Expected: card `ECM000000000123` ends Gold with 270 points (180 + 90), card
`ECM000000000456` ends Platinum with 100 points, and every sale has `cardId`
and `pointsAwarded`.
