/// Units per product in a shop order. `productID` is the product's document id.
Map<String, int> soldUnits(List<Map<String, dynamic>> items) {
  final sold = <String, int>{};
  for (final item in items) {
    final id = '${item['productID'] ?? ''}';
    if (id.isEmpty || id.contains('/')) continue;
    sold[id] = (sold[id] ?? 0) + ((item['pieces'] as num?)?.toInt() ?? 1);
  }
  return sold;
}
