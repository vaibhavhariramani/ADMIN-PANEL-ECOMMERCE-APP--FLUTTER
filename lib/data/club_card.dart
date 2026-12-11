import '../core/format.dart';
import 'models.dart';

/// Club card numbers as the shop app issues them: "ECM" and 12 digits. Older
/// cards may have fewer digits, so any digit run is accepted.
final _cardPattern = RegExp(r'^ECM\d{6,}$');
final _cardInside = RegExp(r'ECM\d{6,}', caseSensitive: false);

/// The card number in [raw] if it is one, else null. Scanners can add spaces
/// or send lower case when Caps Lock is on, so both are forgiven.
String? clubCardNumber(String raw) {
  final code = raw.replaceAll(RegExp(r'\s'), '').toUpperCase();
  return _cardPattern.hasMatch(code) ? code : null;
}

/// Finds a card number typed into another field (a scan that landed in the
/// phone box), returning it and the text with it taken out.
({String card, String rest})? clubCardInside(String text) {
  final m = _cardInside.firstMatch(text);
  if (m == null) return null;
  return (
    card: m.group(0)!.toUpperCase(),
    rest: text.replaceRange(m.start, m.end, '').trim(),
  );
}

/// `ClubCards/{number}`, written by the shop app and the loyalty functions.
/// `tier` is the customer category, set only by the admin panel.
class ClubCard {
  ClubCard(this.id, Map<String, dynamic> m)
    : uid = '${m['uid'] ?? ''}',
      points = asDouble(m['points']).round(),
      converted = asDouble(m['convertedPoints']).round(),
      tier = tierLabels.containsKey(m['tier']) ? '${m['tier']}' : '';

  final String id, uid, tier;
  final int points, converted;

  int get available => points - converted;
  String get tierLabel => tierLabels[tier] ?? 'Regular';
}

/// One point per rupee of the final bill, as the shop app promises.
int pointsFor(double total) => total <= 0 ? 0 : total.round();
