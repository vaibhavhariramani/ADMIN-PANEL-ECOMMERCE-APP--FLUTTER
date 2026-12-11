import '../core/format.dart';

/// One column of the day's accounts. [uncosted] counts units sold with no
/// purchase price on record, which would otherwise inflate the profit.
typedef SalesSide = ({int bills, double sales, double cost, int uncosted});

SalesSide salesSide({
  required List<double> totals,
  required List<(String, int)> lines,
  required Map<String, double> costs,
}) {
  var cost = 0.0;
  var uncosted = 0;
  for (final (id, units) in lines) {
    final each = costs[id] ?? 0;
    if (each > 0) {
      cost += each * units;
    } else {
      uncosted += units;
    }
  }
  return (
    bills: totals.length,
    sales: round2(totals.fold(0, (a, b) => a + b)),
    cost: round2(cost),
    uncosted: uncosted,
  );
}
