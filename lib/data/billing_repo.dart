import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'club_card.dart';
import 'data_provider.dart';
import 'models.dart';

/// Counter sales and the club cards they earn points on.
class BillingRepo {
  static FirebaseFirestore get _db => dataProvider.db;
  static CollectionReference<Map<String, dynamic>> get _cards =>
      _db.collection(Collections.clubCards);

  /// A product by its `barcode` field, or by document id.
  static Future<Doc?> findProduct(String code) async {
    final products = dataProvider.col(Collections.products);
    final byBarcode = await products
        .where('barcode', isEqualTo: code)
        .limit(1)
        .get();
    if (byBarcode.docs.isNotEmpty) return byBarcode.docs.first;
    if (code.contains('/')) return null;
    final byId = await products.doc(code).get();
    return byId.exists ? byId : null;
  }

  static Future<ClubCard?> clubCard(String id) async {
    final d = await _cards.doc(id).get();
    return d.exists ? ClubCard(d.id, d.data()!) : null;
  }

  /// The card of the customer with account [uid], if they have one.
  static Future<ClubCard?> clubCardOf(String uid) async {
    final s = await _cards.where('uid', isEqualTo: uid).limit(1).get();
    return s.docs.isEmpty
        ? null
        : ClubCard(s.docs.first.id, s.docs.first.data());
  }

  static Future<void> setTier(String cardId, String tier) =>
      _cards.doc(cardId).update({
        'tier': tier.isEmpty ? FieldValue.delete() : tier,
        'tierUpdatedAt': FieldValue.serverTimestamp(),
      });

  /// Records a paid counter sale. With a club card, the points, a ledger
  /// entry keyed by the sale and the customer category go in the same
  /// transaction: points are added exactly when the sale is saved, never
  /// without it and never twice.
  static Future<({String id, int points})> checkout({
    required List<BillLine> lines,
    required String tier,
    required String phone,
    String? cardId,
  }) async {
    final sale = _db.collection(Collections.sales).doc();
    final total = billTotal(lines, tier);
    final points = cardId == null ? 0 : pointsFor(total);
    await _db.runTransaction((tx) async {
      final card = cardId == null ? null : _cards.doc(cardId);
      if (card != null) {
        final snap = await tx.get(card);
        if (!snap.exists) throw Exception('Club card $cardId not found.');
      }
      tx.set(sale, {
        'id': sale.id,
        'lines': [for (final l in lines) l.toMap(tier)],
        'total': total,
        'mrpTotal': lines.fold<num>(0, (s, l) => s + l.mrp * l.count),
        'phone': phone,
        'tier': tier,
        'paymentStatus': 'paid',
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': FirebaseAuth.instance.currentUser?.uid,
        if (card != null) ...{'cardId': cardId, 'points': points},
      });
      if (card != null) {
        tx.update(card, {
          if (points > 0) 'points': FieldValue.increment(points),
          'tier': tier.isEmpty ? FieldValue.delete() : tier,
        });
        tx.set(card.collection('PointsLedger').doc(sale.id), {
          'amount': points,
          'saleId': sale.id,
          'awardedAt': FieldValue.serverTimestamp(),
          'awardedBy': FirebaseAuth.instance.currentUser?.uid,
        });
      }
    });
    return (id: sale.id, points: points);
  }

  /// Newest first.
  static Stream<List<Doc>> sales() => dataProvider
      .col(Collections.sales)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs);
}
