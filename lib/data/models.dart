import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/format.dart';

typedef Doc = DocumentSnapshot<Map<String, dynamic>>;

DateTime? _date(Object? v) => v is Timestamp ? v.toDate() : null;
String _str(Object? v) => '${v ?? ''}';

/// `Products/{barcode}`. The shop app reads `selling`, `mrp`, `quantity`
/// (pack size shown to customers), `category` and `tags`. `price` is the cost
/// price. `stock` is the unit count and is absent until someone sets it.
/// Customer categories that can have their own price.
const tierLabels = {
  'silver': 'Silver',
  'gold': 'Gold',
  'diamond': 'Diamond',
  'platinum': 'Platinum',
};

class Product {
  Product(this.id, this.data);
  factory Product.fromDoc(Doc d) => Product(d.id, d.data() ?? {});

  final String id;
  final Map<String, dynamic> data;

  String get name => _str(data['name']);
  String get description => _str(data['description']);
  String get image => _str(data['image']);
  String get packSize => _str(data['quantity']);
  double get mrp => asDouble(data['mrp']);
  double get cost => asDouble(data['price']);
  double get selling => asDouble(data['selling'] ?? data['mrp']);
  /// The price set for a customer category, if there is one.
  double? tierPrice(String tier) {
    final prices = data['tierPrices'];
    final value = prices is Map ? asDouble(prices[tier]) : 0.0;
    return value > 0 ? value : null;
  }

  int? get stock => (data['stock'] as num?)?.toInt();
  bool get isLowStock => stock != null && stock! <= 5;
  String get category {
    final c = data['category'];
    return c is List && c.isNotEmpty ? _str(c.first) : '';
  }

  bool matches(String q) =>
      q.isEmpty || name.toLowerCase().contains(q) || id.toLowerCase().contains(q);
}

class BillLine {
  BillLine({
    required this.barcode,
    required this.name,
    required this.mrp,
    required this.price,
    this.count = 1,
    this.image = '',
    this.description = '',
    this.category = '',
  }) : basePrice = price;

  factory BillLine.fromProduct(Product p) => BillLine(
        barcode: p.id,
        name: p.name,
        mrp: p.mrp,
        price: p.selling,
        image: p.image,
        description: p.description,
        category: p.category,
      );

  factory BillLine.fromMap(Map<String, dynamic> m) => BillLine(
        barcode: _str(m['barcode']),
        name: _str(m['name']),
        mrp: asDouble(m['mrp']),
        price: asDouble(m['price']),
        count: (m['count'] as num?)?.toInt() ?? 1,
        image: _str(m['image']),
        description: _str(m['description']),
        category: _str(m['category']),
      );

  /// Empty for items typed in by hand that aren't in the catalog.
  final String barcode;
  final String name;
  final double mrp;
  double price;

  /// The price without any customer category.
  double basePrice;

  /// Set by hand on this bill, so changing the category leaves it alone.
  bool manual = false;
  int count;
  final String image;
  final String description;
  final String category;

  double get total => price * count;

  Map<String, dynamic> toMap() => {
        'barcode': barcode,
        'image': image,
        'name': name,
        'mrp': mrp,
        'price': price,
        'count': count,
        'description': description,
        'category': category,
      };
}

double billTotal(List<BillLine> lines) => round2(lines.fold(0, (s, l) => s + l.total));
double billMrpTotal(List<BillLine> lines) =>
    round2(lines.fold(0, (s, l) => s + l.mrp * l.count));

class InvoiceRequest {
  InvoiceRequest.fromDoc(Doc d) : this._(d.id, d.data() ?? {});
  InvoiceRequest._(this.id, Map<String, dynamic> m)
      : byUid = _str(m['requestedByUid']),
        byName = _str(m['requestedByName']),
        lines = [
          for (final p in (m['products'] as List? ?? []))
            BillLine.fromMap(Map<String, dynamic>.from(p as Map))
        ],
        total = asDouble(m['total']),
        phone = _str(m['customerPhone']),
        status = _str(m['status']),
        cardId = _str(m['cardId']),
        approvedOrderId = _str(m['approvedOrderId']),
        createdAt = _date(m['createdAt']),
        reviewedByName = _str(m['reviewedByName']),
        reviewedAt = _date(m['reviewedAt']),
        rejectionReason = _str(m['rejectionReason']);

  final String id, byUid, byName, phone, status, reviewedByName, rejectionReason;
  final String cardId, approvedOrderId;
  final List<BillLine> lines;
  final double total;
  final DateTime? createdAt, reviewedAt;

  int get itemCount => lines.fold(0, (s, l) => s + l.count);
}

class Shift {
  Shift.fromDoc(Doc d) : this._(d.id, d.data() ?? {});
  Shift._(this.id, Map<String, dynamic> m)
      : uid = _str(m['employeeUid']),
        name = _str(m['employeeName']),
        clockIn = _date(m['clockIn']),
        clockOut = _date(m['clockOut']),
        status = _str(m['status']),
        rejectionReason = _str(m['rejectionReason']);

  final String id, uid, name, status, rejectionReason;
  final DateTime? clockIn, clockOut;

  /// From the two server timestamps; the stored `hoursWorked` came from the
  /// employee's own clock.
  double? get hours => clockIn == null || clockOut == null
      ? null
      : clockOut!.difference(clockIn!).inSeconds / 3600;
}
