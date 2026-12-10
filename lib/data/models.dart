import 'package:cloud_firestore/cloud_firestore.dart';

/// Reads a Firestore field as a display string, never returning null.
String asString(Object? value) => value == null ? '' : value.toString();

/// Reads a Firestore field as a number, accepting numbers or numeric strings.
num asNum(Object? value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value.trim()) ?? 0;
  return 0;
}

/// Reads a Firestore field as a list of strings. A single value becomes a
/// one-item list, and empty values are dropped.
List<String> asStringList(Object? value) {
  if (value is Iterable) {
    return value
        .where((e) => e != null && e.toString().isNotEmpty)
        .map((e) => e.toString())
        .toList();
  }
  if (value == null || value.toString().isEmpty) return [];
  return [value.toString()];
}

typedef Doc = DocumentSnapshot<Map<String, dynamic>>;

extension DocFields on Doc {
  Map<String, dynamic> get map => data() ?? const {};
  String str(String field) => asString(map[field]);
  num number(String field) => asNum(map[field]);
}

/// Order statuses used by the customer, admin and delivery apps.
class OrderStatus {
  static const placed = 'Order Placed';
  static const accepted = 'Order Accepted';
  static const pickedUp = 'Order PickedUp';
  static const completed = 'Order Completed';
  static const cancelled = 'Order Cancelled';

  static const all = [placed, accepted, pickedUp, completed, cancelled];
}

class UserData {
  UserData(this.doc);
  final Doc doc;
  String get profile => doc.str('profile');
  String get name => doc.str('name');
  String get phone => doc.str('number');
  String get region => doc.str('region');
  String get pincode => doc.str('pincode');
}

class EmployeeData {
  EmployeeData(this.doc);
  final Doc doc;
  String get id => doc.id;
  String get image => doc.str('image');
  String get name => doc.str('name');
  String get role => doc.str('role');
  String get phone => doc.str('phone');
  String get mail => doc.str('mail');
  String get vehicleNo => doc.str('no');
  String get licence => doc.str('licence');
}
