import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';

/// Firestore collection names shared with the customer and delivery apps.
class Collections {
  static const banners = 'Banners';
  static const regions = 'Regions';
  static const employee = 'Employee';
  static const orders = 'Orders';
  static const items = 'Items';
  static const category = 'Category';
  static const tags = 'Tags';
  static const products = 'Products';
  static const users = 'Users';
  static const admins = 'Admins';
  static const clubCards = 'ClubCards';
  static const sales = 'Sales';
}

class DataProvider {
  FirebaseFirestore get db => FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> col(String name) =>
      db.collection(name);

  Stream<List<Doc>> _docs(Query<Map<String, dynamic>> query) =>
      query.snapshots().map((s) => s.docs);

  Stream<List<Doc>> banners() => _docs(col(Collections.banners));

  Stream<List<Doc>> regions() => _docs(col(Collections.regions));

  Stream<List<Doc>> employees() => _docs(col(Collections.employee));

  Stream<List<Doc>> users() => _docs(col(Collections.users));

  /// All orders, newest first.
  Stream<List<Doc>> orders() =>
      _docs(col(Collections.orders).orderBy('booking', descending: true));

  Stream<List<Doc>> orderItems(String orderId) =>
      _docs(col(Collections.items).where('orderID', isEqualTo: orderId));

  Stream<Doc> order(String orderId) =>
      col(Collections.orders).doc(orderId).snapshots();

  /// Categories sorted by their `index` field (stored as a number or string).
  Stream<List<Doc>> categories() => _docs(col(Collections.category)).map(
    (docs) =>
        docs.toList()
          ..sort((a, b) => a.number('index').compareTo(b.number('index'))),
  );

  Stream<List<Doc>> subTags() => _docs(col(Collections.tags));

  Stream<List<Doc>> products({String? category}) {
    Query<Map<String, dynamic>> q = col(Collections.products);
    if (category != null && category.isNotEmpty) {
      q = q.where('category', arrayContains: category);
    }
    return _docs(q);
  }

  /// Search keywords stored with each product so the customer app can query
  /// `search arrayContains <prefix>`.
  static List<String> searchKeywords(String name) {
    final words = name.toLowerCase().split(RegExp(r'\s+'));
    final keys = <String>{};
    for (final word in words.where((w) => w.isNotEmpty)) {
      for (var i = 1; i <= word.length; i++) {
        keys.add(word.substring(0, i));
      }
    }
    return keys.toList();
  }
}

final dataProvider = DataProvider();
