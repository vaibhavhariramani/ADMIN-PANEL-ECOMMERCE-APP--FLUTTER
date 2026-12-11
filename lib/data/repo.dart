import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/format.dart';
import '../core/session.dart';
import 'club_card.dart';
import 'day_book.dart';
import 'models.dart';
import 'offer_math.dart';
import 'order_stock.dart';
import 'shared_stream.dart';

FirebaseFirestore get _db => FirebaseFirestore.instance;
CollectionReference<Map<String, dynamic>> _col(String name) =>
    _db.collection(name);

Map<String, dynamic> _review(Session s, String status, [String? reason]) => {
  'status': status,
  'reviewedBy': s.uid,
  'reviewedByName': s.name,
  'reviewedAt': FieldValue.serverTimestamp(),
  if (reason != null) 'rejectionReason': reason,
};

DateTime _sortDate(DateTime? d) => d ?? DateTime.now();

class ProductRepo {
  static final _shared = SharedStream<List<Product>>(
    () => _col('Products').snapshots().map((s) {
      final list = s.docs.map(Product.fromDoc).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    }),
  );

  static Stream<List<Product>> watch() => _shared.stream;

  /// Instant from the cached catalogue when it's loaded, which a live listener
  /// keeps current; otherwise one document read.
  static Future<Product?> lookup(String barcode) async =>
      _shared.last?.where((p) => p.id == barcode).firstOrNull ??
      await find(barcode);

  static Future<Product?> find(String barcode) async {
    if (barcode.isEmpty || barcode.contains('/')) return null;
    final d = await _col('Products').doc(barcode).get();
    return d.exists ? Product.fromDoc(d) : null;
  }

  /// Merges, so fields written elsewhere (stock, extra tags) survive edits.
  static Future<void> save({
    required String barcode,
    required Product? existing,
    required String name,
    required String description,
    required String packSize,
    required double mrp,
    required double cost,
    required double selling,
    required String image,
    required String category,
    required int? stock,
    bool clearStock = false,
  }) async {
    final ref = _col('Products').doc(barcode);
    if (existing == null && (await ref.get()).exists) {
      throw Exception('A product with barcode $barcode already exists.');
    }
    List<Object?> withCategory(Object? old) => [
      category,
      ...(old is List && old.length > 1 ? old.skip(1) : [null]),
    ];
    final values = <String, Object?>{
      'barcode': barcode,
      'name': name,
      'description': description,
      'quantity': packSize,
      'mrp': mrp,
      'price': cost,
      'selling': selling,
      'image': image,
      'category': withCategory(existing?.data['category']),
      'tags': withCategory(existing?.data['tags']),
    };
    // An editor left open must not undo an offer or another person's edit.
    if (existing != null) {
      final before = <String, Object?>{
        'barcode': barcode,
        'name': existing.name,
        'description': existing.description,
        'quantity': existing.packSize,
        'mrp': existing.mrp,
        'price': existing.cost,
        'selling': existing.selling,
        'image': existing.image,
      };
      values.removeWhere((k, v) => before.containsKey(k) && before[k] == v);
      if (category == existing.category) {
        values
          ..remove('category')
          ..remove('tags');
      }
    }
    if (stock != null) values['stock'] = stock;
    if (clearStock) values['stock'] = FieldValue.delete();
    if (values.isNotEmpty) await ref.set(values, SetOptions(merge: true));
  }

  /// Changes the everyday price, or one customer category's. Null removes a
  /// category price.
  static Future<void> setPrice(String id, double? price, {String tier = ''}) =>
      _col('Products').doc(id).update({
        if (tier.isEmpty)
          'selling': price
        else
          'tierPrices.$tier': price ?? FieldValue.delete(),
      });

  static Future<void> setStock(String id, int stock) =>
      _col('Products').doc(id).update({'stock': stock});

  static Future<void> addStock(String id, int delta) =>
      _col('Products').doc(id).update({'stock': FieldValue.increment(delta)});

  static Future<void> delete(String id) => _col('Products').doc(id).delete();
}

class CategoryRepo {
  static final _shared = SharedStream<List<Doc>>(
    () => _col('Category').snapshots().map((s) {
      final list = [...s.docs];
      list.sort(
        (a, b) =>
            asDouble(a.data()['index']).compareTo(asDouble(b.data()['index'])),
      );
      return list;
    }),
  );
  static Stream<List<Doc>> watch() => _shared.stream;

  /// The document id is the category name, so renaming moves the document and
  /// re-tags its products.
  static Future<void> save({
    required String? oldId,
    required String name,
    required String index,
    required String icon,
    required String image,
  }) async {
    if (name.contains('/')) throw Exception('Names cannot contain "/".');
    final ref = _col('Category').doc(name);
    if (name != oldId && (await ref.get()).exists) {
      throw Exception('A category called "$name" already exists.');
    }
    await ref.set({
      'index': index,
      'name': name,
      'tag': name,
      'icon': icon,
      'image': image,
    }, SetOptions(merge: true));
    if (oldId == null || oldId == name) return;

    final products =
        await _col('Products').where('category', arrayContains: oldId).get();
    List<Object?> retag(Object? list) => [
      for (final v in (list as List? ?? [])) v == oldId ? name : v,
    ];
    for (var i = 0; i < products.docs.length; i += 400) {
      final batch = _db.batch();
      for (final p in products.docs.skip(i).take(400)) {
        batch.update(p.reference, {
          'category': retag(p.data()['category']),
          'tags': retag(p.data()['tags']),
        });
      }
      await batch.commit();
    }
    await _col('Category').doc(oldId).delete();
  }

  static Future<void> delete(String id) => _col('Category').doc(id).delete();
}

/// Documents whose `booking` (microseconds) falls on [date].
Query<Map<String, dynamic>> onDay(String collection, DateTime date) => _col(
      collection,
    )
    .where(
      'booking',
      isGreaterThanOrEqualTo:
          DateTime(date.year, date.month, date.day).microsecondsSinceEpoch,
    )
    .where(
      'booking',
      isLessThan:
          DateTime(date.year, date.month, date.day + 1).microsecondsSinceEpoch,
    );

class BillRepo {
  /// Records a finished walk-in sale. When it approves an employee's request,
  /// the request is checked and closed in the same transaction, so it can't be
  /// billed twice.
  static Future<String> finalize({
    required Session session,
    required List<BillLine> lines,
    required String phone,
    String? requestId,
    String tier = '',
    String? cardId,
  }) async {
    final order = _col('OfflineOrders').doc();
    final request =
        requestId == null ? null : _col('InvoiceRequests').doc(requestId);
    final total = billTotal(lines);
    final mrpTotal = billMrpTotal(lines);
    final sold = <String, int>{};
    for (final l in lines) {
      if (l.barcode.isNotEmpty) {
        sold[l.barcode] = (sold[l.barcode] ?? 0) + l.count;
      }
    }

    await _db.runTransaction((tx) async {
      if (request != null) {
        final snap = await tx.get(request);
        if (snap.data()?['status'] != 'pending') {
          throw Exception('This request has already been reviewed.');
        }
      }
      final tracked = <DocumentReference<Map<String, dynamic>>, int>{};
      for (final entry in sold.entries) {
        final ref = _col('Products').doc(entry.key);
        final snap = await tx.get(ref);
        if (snap.data()?['stock'] is num) tracked[ref] = entry.value;
      }

      tx.set(order, {
        'id': order.id,
        'image': lines.first.image,
        'total': total,
        'mrptotal': mrpTotal,
        'saving': round2(mrpTotal - total),
        'delivery': 'order completed',
        'booking': DateTime.now().microsecondsSinceEpoch,
        'name': 'Customer',
        'address': 'From Shop',
        'phone': phone,
        'status': 'Order Complete',
        'createdBy': session.uid,
        if (tier.isNotEmpty) 'tier': tier,
        // Kept on the sale so points can be checked or re-sent later.
        if (cardId != null && cardId.isNotEmpty) ...{
          'cardId': cardId,
          'pointsDue': pointsFor(total),
        },
      });
      tx.set(_col('BillItems').doc(order.id), {
        'orderID': order.id,
        'images': [for (final l in lines) l.image],
        'product': [for (final l in lines) l.name],
        'barcodes': [for (final l in lines) l.barcode],
        'desc': [for (final l in lines) l.description],
        'cat': [for (final l in lines) l.category],
        'prices': [for (final l in lines) l.price],
        'mrp': [for (final l in lines) l.mrp],
        'count': [for (final l in lines) l.count],
      });
      tracked.forEach(
        (ref, units) => tx.update(ref, {'stock': FieldValue.increment(-units)}),
      );
      if (request != null) {
        tx.update(request, {
          ..._review(session, 'approved'),
          'approvedOrderId': order.id,
          // What was approved, which the reviewer may have changed.
          'products': [for (final l in lines) l.toMap()],
          'total': total,
          'mrptotal': mrpTotal,
        });
      }
    });
    return order.id;
  }

  static Future<void> submitForApproval({
    required Session session,
    required List<BillLine> lines,
    required String phone,
    String? cardId,
  }) => _col('InvoiceRequests').add({
    if (cardId != null) 'cardId': cardId,
    'requestedByUid': session.uid,
    'requestedByName': session.name,
    'requestedByEmail': session.email,
    'products': [for (final l in lines) l.toMap()],
    'mrptotal': billMrpTotal(lines),
    'total': billTotal(lines),
    'customerPhone': phone,
    'status': 'pending',
    'createdAt': FieldValue.serverTimestamp(),
  });

  static Future<void> reject(Session s, String requestId, String reason) =>
      _col(
        'InvoiceRequests',
      ).doc(requestId).update(_review(s, 'rejected', reason));

  /// Newest first. Sorted here so an employee's filtered query needs no index.
  static Stream<List<InvoiceRequest>> requests(Session s) {
    Query<Map<String, dynamic>> q = _col('InvoiceRequests');
    if (!s.isAdmin) q = q.where('requestedByUid', isEqualTo: s.uid);
    return q.snapshots().map((snap) {
      final list = snap.docs.map(InvoiceRequest.fromDoc).toList();
      list.sort(
        (a, b) => _sortDate(b.createdAt).compareTo(_sortDate(a.createdAt)),
      );
      return list;
    });
  }

  /// One day's shop bills, newest first.
  static Stream<List<Doc>> walkInOn(DateTime date) => onDay(
    'OfflineOrders',
    date,
  ).orderBy('booking', descending: true).snapshots().map((s) => s.docs);

  /// Shop bills from the start of [date] until now, for the home chart.
  static Stream<List<Doc>> walkInSince(DateTime date) => _col('OfflineOrders')
      .where(
        'booking',
        isGreaterThanOrEqualTo:
            DateTime(date.year, date.month, date.day).microsecondsSinceEpoch,
      )
      .snapshots()
      .map((s) => s.docs);

  static Future<List<BillLine>> walkInLines(String orderId) async {
    final m = (await _col('BillItems').doc(orderId).get()).data();
    if (m == null) return [];
    final names = m['product'] as List? ?? [];
    Object? at(String key, int i) {
      final list = m[key] as List? ?? [];
      return i < list.length ? list[i] : null;
    }

    return [
      for (var i = 0; i < names.length; i++)
        BillLine.fromMap({
          'name': names[i],
          'barcode': at('barcodes', i),
          'price': at('prices', i),
          'mrp': at('mrp', i),
          'count': at('count', i),
          'image': at('images', i),
        }),
    ];
  }
}

/// Today's takings and what the goods sold had cost, for the shop counter and
/// for online orders. Cost uses each product's current purchase price.
class AccountsRepo {
  static Stream<SalesSide> shop(DateTime date) =>
      onDay('OfflineOrders', date).snapshots().asyncMap(
        (s) => _side(s.docs, (id) async {
          final lines = await BillRepo.walkInLines(id);
          return [for (final l in lines) (l.barcode, l.count)];
        }),
      );

  static Stream<SalesSide> online(DateTime date) => onDay(
    'Orders',
    date,
  ).snapshots().asyncMap(
    (s) => _side(s.docs, (id) async {
      final items = await _col('Items').where('orderID', isEqualTo: id).get();
      final sold = soldUnits([for (final d in items.docs) d.data()]);
      return [for (final e in sold.entries) (e.key, e.value)];
    }),
  );

  static Future<SalesSide> _side(
    List<Doc> orders,
    Future<List<(String, int)>> Function(String orderId) linesOf,
  ) async {
    final lines = [
      for (final list in await Future.wait(orders.map((o) => linesOf(o.id))))
        ...list,
    ];
    final ids = {
      for (final (id, _) in lines)
        if (id.isNotEmpty && !id.contains('/')) id,
    };
    final products = await Future.wait(ids.map(ProductRepo.lookup));
    return salesSide(
      totals: [for (final o in orders) asDouble(o.data()!['total'])],
      lines: lines,
      costs: {
        for (final p in products)
          if (p != null) p.id: p.cost,
      },
    );
  }
}

class OrderRepo {
  static const statuses = [
    'Order Placed',
    'Order Accepted',
    'Order PickedUp',
    'Order Completed',
  ];

  static Stream<List<Doc>> watch({int limit = 300}) => _col('Orders')
      .orderBy('booking', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs);

  static Stream<List<Doc>> items(String orderId) => _col(
    'Items',
  ).where('orderID', isEqualTo: orderId).snapshots().map((s) => s.docs);

  /// Accepting an order takes its items out of stock. `stockDeducted` on the
  /// order stops a second tap or a second admin deducting again.
  static Future<void> setStatus(String id, String status) async {
    final order = _col('Orders').doc(id);
    if (status != 'Order Accepted') return order.update({'status': status});

    final lines = await _col('Items').where('orderID', isEqualTo: id).get();
    final sold = soldUnits([for (final d in lines.docs) d.data()]);
    await _db.runTransaction((tx) async {
      final done = (await tx.get(order)).data()?['stockDeducted'] == true;
      final tracked = <DocumentReference<Map<String, dynamic>>, int>{};
      if (!done) {
        for (final entry in sold.entries) {
          final ref = _col('Products').doc(entry.key);
          if ((await tx.get(ref)).data()?['stock'] is num) {
            tracked[ref] = entry.value;
          }
        }
      }
      tracked.forEach(
        (ref, units) => tx.update(ref, {'stock': FieldValue.increment(-units)}),
      );
      tx.update(order, {'status': status, 'stockDeducted': true});
    });
  }
}

class AttendanceRepo {
  static Stream<List<Shift>> watch(Session s) {
    Query<Map<String, dynamic>> q = _col('Attendance');
    if (!s.isAdmin) q = q.where('employeeUid', isEqualTo: s.uid);
    return q.snapshots().map((snap) {
      final list = snap.docs.map(Shift.fromDoc).toList();
      list.sort((a, b) => _sortDate(b.clockIn).compareTo(_sortDate(a.clockIn)));
      return list;
    });
  }

  static Future<void> clockIn(Session s) => _col('Attendance').add({
    'employeeUid': s.uid,
    'employeeName': s.name,
    'employeeEmail': s.email,
    'clockIn': FieldValue.serverTimestamp(),
    'clockOut': null,
    'hoursWorked': null,
    'status': 'open',
  });

  static Future<void> clockOut(Shift shift) {
    final hours = DateTime.now().difference(shift.clockIn!).inSeconds / 3600;
    return _col('Attendance').doc(shift.id).update({
      'clockOut': FieldValue.serverTimestamp(),
      'hoursWorked': round2(hours),
      'status': 'pending',
    });
  }

  static Future<void> review(
    Session s,
    String id, {
    required bool approve,
    String? reason,
  }) => _col(
    'Attendance',
  ).doc(id).update(_review(s, approve ? 'approved' : 'rejected', reason));
}

class OfferRepo {
  static Stream<List<Doc>> watch() => _col(
    'Offers',
  ).orderBy('createdAt', descending: true).snapshots().map((s) => s.docs);

  /// Offers work by lowering `selling`, which the shop app already shows as a
  /// discount. The previous prices are kept so ending the offer restores them.
  static Future<void> create(
    Session s, {
    required String title,
    required int percent,
    required List<String> productIds,
  }) async {
    final active = await _col('Offers').where('active', isEqualTo: true).get();
    final taken = {
      for (final o in active.docs) ...(o.data()['previous'] as Map? ?? {}).keys,
    };
    if (productIds.any(taken.contains)) {
      throw Exception('Some of these products are already in an active offer.');
    }
    final offer = _col('Offers').doc();
    await _db.runTransaction((tx) async {
      final products = <DocumentSnapshot<Map<String, dynamic>>>[
        for (final id in productIds) await tx.get(_col('Products').doc(id)),
      ];
      final previous = <String, double>{};
      final applied = <String, double>{};
      for (final d in products.where((d) => d.exists)) {
        final p = Product.fromDoc(d);
        previous[p.id] = p.selling;
        applied[p.id] = offerPrice(
          mrp: p.mrp,
          selling: p.selling,
          percent: percent,
        );
        tx.update(d.reference, {'selling': applied[p.id]});
      }
      tx.set(offer, {
        'title': title,
        'percent': percent,
        'previous': previous,
        'applied': applied,
        'active': true,
        'createdBy': s.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Prices edited by hand during the offer are left as they are.
  static Future<void> end(String offerId) => _db.runTransaction((tx) async {
    final ref = _col('Offers').doc(offerId);
    final data = (await tx.get(ref)).data();
    if (data == null || data['active'] != true) return;
    final previous = Map<String, dynamic>.from(data['previous'] as Map? ?? {});
    final applied = Map<String, dynamic>.from(data['applied'] as Map? ?? {});
    final products = <DocumentSnapshot<Map<String, dynamic>>>[
      for (final id in previous.keys) await tx.get(_col('Products').doc(id)),
    ];
    for (final d in products.where((d) => d.exists)) {
      if (Product.fromDoc(d).selling == asDouble(applied[d.id])) {
        tx.update(d.reference, {'selling': asDouble(previous[d.id])});
      }
    }
    tx.update(ref, {'active': false, 'endedAt': FieldValue.serverTimestamp()});
  });
}

class BannerRepo {
  static Stream<List<Doc>> watch() =>
      _col('Banners').snapshots().map((s) => s.docs);

  /// The shop app's home carousel shows banners whose `screen` is "slide".
  static Future<void> add(String image) =>
      _col('Banners').add({'image': image, 'screen': 'slide'});

  static Future<void> delete(String id) => _col('Banners').doc(id).delete();
}

class StaffRepo {
  static final _shared = SharedStream<List<Doc>>(
    () => _col('Staff').snapshots().map((s) => s.docs),
  );
  static Stream<List<Doc>> watch() => _shared.stream;
}

class StoreRepo {
  static const defaultName = 'Ecom Store';
  static const defaultAddress =
      '123 Market Road, Your City';

  static Future<({String name, String address})> load() async {
    Map<String, dynamic>? m;
    try {
      m = (await _db.doc('Settings/store').get()).data();
    } on FirebaseException {
      m = null; // An unreadable setting shouldn't block printing a bill.
    }
    return (
      name: '${m?['name'] ?? defaultName}',
      address: '${m?['address'] ?? defaultAddress}',
    );
  }

  static Future<void> save(String name, String address) =>
      _db.doc('Settings/store').set({'name': name, 'address': address});
}

class CustomerRepo {
  /// The card, or null if no customer has that number.
  static Future<ClubCard?> clubCard(String id) async {
    final d = await _col('ClubCards').doc(id).get();
    return d.exists ? ClubCard(d.id, d.data()!) : null;
  }

  /// The customer's card, found from their account.
  static Future<ClubCard?> clubCardOf(String uid) async {
    if (uid.isEmpty) return null;
    final s =
        await _col('ClubCards').where('uid', isEqualTo: uid).limit(1).get();
    return s.docs.isEmpty
        ? null
        : ClubCard(s.docs.first.id, s.docs.first.data());
  }

  /// Saves the customer category on the card, so the next scan applies it.
  static Future<void> setCardTier(String id, String tier) =>
      _col('ClubCards').doc(id).update({
        'tier': tier.isEmpty ? FieldValue.delete() : tier,
        'tierUpdatedAt': FieldValue.serverTimestamp(),
      });

  /// Records on the sale how many points it earned, once they are added.
  static Future<void> markPointsAwarded(String orderId, int points) =>
      _col('OfflineOrders').doc(orderId).update({
        'pointsAwarded': points,
        'pointsAwardedAt': FieldValue.serverTimestamp(),
      });
}
