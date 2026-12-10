import 'models.dart';

/// Customer categories. Each can have its own price per product
/// (`Products.tierPrices.<key>`); the customer app shows the label.
const tierLabels = {
  'silver': 'Silver',
  'gold': 'Gold',
  'diamond': 'Diamond',
  'platinum': 'Platinum',
};

/// Club card numbers, as the customer app shows them in its QR code: a few
/// letters and then digits (for example `VDS123456789012`). Product barcodes
/// are digits only, so the two never clash.
final _cardPattern = RegExp(r'^[A-Z]{2,5}\d{8,}$');
final _cardInside = RegExp(r'[A-Za-z]{2,5}\d{8,}');

/// The card number in [raw] if it is one, else null. Scanners can add spaces
/// or send lower case when Caps Lock is on, so both are forgiven.
String? clubCardNumber(String raw) {
  final code = raw.replaceAll(RegExp(r'\s'), '').toUpperCase();
  return _cardPattern.hasMatch(code) ? code : null;
}

/// A card number scanned into another field (such as the phone box): the
/// card and the text with it taken out.
({String card, String rest})? clubCardInside(String text) {
  final m = _cardInside.firstMatch(text);
  if (m == null) return null;
  return (
    card: m.group(0)!.toUpperCase(),
    rest: text.replaceRange(m.start, m.end, '').trim(),
  );
}

/// `ClubCards/{number}`. The customer app creates it with zero points; only
/// admins change points or `tier` (the customer category).
class ClubCard {
  ClubCard(this.id, Map<String, dynamic> m)
    : uid = asString(m['uid']),
      points = asNum(m['points']).round(),
      converted = asNum(m['convertedPoints']).round(),
      tier = tierLabels.containsKey(m['tier']) ? '${m['tier']}' : '';

  final String id, uid, tier;
  final int points, converted;

  int get available => points - converted;
  String get tierLabel => tierLabels[tier] ?? 'Regular';
}

/// One point per rupee of the final bill.
int pointsFor(num total) => total <= 0 ? 0 : total.round();

/// One row of a counter bill.
class BillLine {
  BillLine({
    required this.productId,
    required this.name,
    required this.mrp,
    required this.selling,
    this.tierPrices = const {},
    this.count = 1,
  });

  factory BillLine.fromProduct(Doc d) => BillLine(
    productId: d.id,
    name: d.str('name'),
    mrp: d.number('mrp'),
    selling: d.number('selling') > 0 ? d.number('selling') : d.number('mrp'),
    tierPrices: {
      for (final e in ((d.map['tierPrices'] as Map?) ?? const {}).entries)
        if (asNum(e.value) > 0) '${e.key}': asNum(e.value),
    },
  );

  final String productId, name;
  final num mrp, selling;
  final Map<String, num> tierPrices;
  int count;

  /// The category's own price if the product has one, else the selling price.
  num priceFor(String tier) => tierPrices[tier] ?? selling;

  Map<String, dynamic> toMap(String tier) => {
    'productId': productId,
    'name': name,
    'mrp': mrp,
    'price': priceFor(tier),
    'count': count,
  };
}

num billTotal(List<BillLine> lines, String tier) =>
    lines.fold<num>(0, (s, l) => s + l.priceFor(tier) * l.count);
