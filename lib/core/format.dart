import 'package:intl/intl.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _whole = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String money(num v) => v == v.roundToDouble() ? _whole.format(v) : _money.format(v);

/// Firestore holds numbers as int, double or string depending on which
/// screen (or app) wrote them.
double asDouble(Object? v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

double round2(double v) => (v * 100).round() / 100;

/// `booking` is microseconds since epoch. Walk-in bills written before the
/// rebuild stored a meaningless small number, which has no date.
DateTime? bookingDate(Object? v) {
  if (v is! num || v < 1000000000000000) return null;
  return DateTime.fromMicrosecondsSinceEpoch(v.toInt());
}

String dateTime(DateTime? d) =>
    d == null ? '—' : DateFormat('d MMM yyyy, h:mm a').format(d);
String time(DateTime? d) => d == null ? '—' : DateFormat.jm().format(d);
String day(DateTime? d) => d == null ? '—' : DateFormat('EEE, d MMM').format(d);

/// Calendar days are stored as `yyyy-MM-dd`, which sorts and range-queries.
String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

bool isToday(DateTime? d) {
  final now = DateTime.now();
  return d != null && d.year == now.year && d.month == now.month && d.day == now.day;
}

String phoneKey(String? raw) {
  final digits = (raw ?? '').replaceAll(RegExp(r'\D'), '');
  return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
}
