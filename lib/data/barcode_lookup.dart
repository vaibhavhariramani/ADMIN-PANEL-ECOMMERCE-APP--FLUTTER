import 'dart:convert';

import 'package:http/http.dart' as http;

/// What a public barcode database knows about a product. It has no prices.
typedef ProductHint = ({String name, String description, String packSize, String image});

/// Reads one Open Food Facts style response; null if it doesn't name a product.
ProductHint? parseHint(Map<String, dynamic> json) {
  final p = json['product'];
  if (p is! Map) return null;
  String text(String key) => '${p[key] ?? ''}'.trim();
  final brand = text('brands').split(',').first.trim();
  var name = text('product_name');
  if (name.isEmpty) return null;
  if (brand.isNotEmpty && !name.toLowerCase().contains(brand.toLowerCase())) {
    name = '$brand $name';
  }
  return (
    name: name,
    description: text('generic_name'),
    packSize: text('quantity'),
    image: text('image_front_url'),
  );
}

/// Asks the free food, beauty and household databases at once. Only the barcode
/// is sent. Gives up after a few seconds so billing isn't held up.
Future<ProductHint?> lookupBarcode(String barcode) async {
  if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) return null;
  Future<ProductHint?> ask(String host) async {
    try {
      final response = await http
          .get(Uri.https(host, '/api/v2/product/$barcode.json',
              {'fields': 'product_name,brands,generic_name,quantity,image_front_url'}))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) return null;
      return parseHint(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      return null; // Unreachable or odd reply: the form is simply typed by hand.
    }
  }

  final found = await Future.wait([
    ask('world.openfoodfacts.org'),
    ask('world.openbeautyfacts.org'),
    ask('world.openproductsfacts.org'),
  ]);
  return found.nonNulls.firstOrNull;
}
