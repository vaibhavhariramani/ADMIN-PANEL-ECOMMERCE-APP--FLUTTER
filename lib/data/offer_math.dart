import '../core/format.dart';

/// Selling price during an offer: [percent] off MRP, never above the price
/// the product already sells at.
double offerPrice({required double mrp, required double selling, required int percent}) {
  if (mrp <= 0) return selling;
  final discounted = round2(mrp * (100 - percent) / 100);
  return discounted < selling ? discounted : selling;
}
