import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../core/session.dart';
import 'models.dart';

FirebaseFirestore get _db => FirebaseFirestore.instance;
CollectionReference<Map<String, dynamic>> _col(String name) => _db.collection(name);
Stream<List<Doc>> _docs(Query<Map<String, dynamic>> q) => q.snapshots().map((s) => s.docs);
Stream<Map<String, dynamic>> _doc(String path) =>
    _db.doc(path).snapshots().map((d) => d.data() ?? <String, dynamic>{});

/// Someone who signed up and is waiting for a super admin to let them in.
class JoinRepo {
  static Stream<List<Doc>> watch() => _docs(_col('JoinRequests'));
  static Stream<Map<String, dynamic>> mine(String uid) => _doc('JoinRequests/$uid');

  static Future<void> request(String uid, String name, String email) =>
      _col('JoinRequests').doc(uid).set(
          {'name': name, 'email': email, 'createdAt': FieldValue.serverTimestamp()});

  static Future<void> remove(String uid) => _col('JoinRequests').doc(uid).delete();
}

/// `Profiles/{uid}`: name, photo and weekly availability. Managers read these
/// to build the roster, so nothing private goes here.
class ProfileRepo {
  static Stream<Map<String, dynamic>> watch(String uid) => _doc('Profiles/$uid');
  static Stream<List<Doc>> all() => _docs(_col('Profiles'));
  static Future<void> save(String uid, Map<String, Object?> values) =>
      _col('Profiles').doc(uid).set(values, SetOptions(merge: true));
  static Future<void> replaceAvailability(String uid, Map<String, Object?> week) =>
      _col('Profiles').doc(uid).update({'availability': week});
}

/// `Identity/{uid}`: address and ID check, visible to its owner and super
/// admins only. The card photo is deleted once it has been checked.
class IdentityRepo {
  static Stream<Map<String, dynamic>> watch(String uid) => _doc('Identity/$uid');
  static Reference photo(String uid) => FirebaseStorage.instance.ref('ids/$uid/card.jpg');

  static Future<void> submit(String uid,
          {required String address, required String last4}) =>
      _col('Identity').doc(uid).set({
        'address': address,
        'last4': last4,
        'status': 'pending',
        'consentAt': FieldValue.serverTimestamp(),
      });

  static Future<void> review(Session s, String uid, {required bool verified}) async {
    await _col('Identity').doc(uid).update({
      'status': verified ? 'verified' : 'rejected',
      'reviewedBy': s.uid,
      'reviewedAt': FieldValue.serverTimestamp(),
    });
    try {
      await photo(uid).delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }
}

/// One person's planned shift on one day, keyed so a day holds one per person.
class RosterRepo {
  static Stream<List<Doc>> between(String from, String to) => _docs(_col('Roster')
      .where('date', isGreaterThanOrEqualTo: from)
      .where('date', isLessThanOrEqualTo: to));

  static Future<void> set(
          {required String uid,
          required String name,
          required String date,
          required String start,
          required String end}) =>
      _col('Roster')
          .doc('${uid}_$date')
          .set({'uid': uid, 'name': name, 'date': date, 'start': start, 'end': end});

  static Future<void> remove(String id) => _col('Roster').doc(id).delete();

  static Future<void> copy(List<Doc> entries, String Function(String date) newDate) async {
    final batch = _db.batch();
    for (final e in entries) {
      final m = Map<String, dynamic>.from(e.data()!);
      m['date'] = newDate('${m['date']}');
      batch.set(_col('Roster').doc('${m['uid']}_${m['date']}'), m);
    }
    await batch.commit();
  }
}

class LeaveRepo {
  static Stream<List<Doc>> watch(Session s) {
    Query<Map<String, dynamic>> q = _col('Leaves');
    if (!s.isAdmin) q = q.where('uid', isEqualTo: s.uid);
    return _docs(q).map((docs) => [...docs]
      ..sort((a, b) => '${b.data()!['from']}'.compareTo('${a.data()!['from']}')));
  }

  static Future<void> request(Session s,
          {required String type,
          required String from,
          required String to,
          required String reason}) =>
      _col('Leaves').add({
        'uid': s.uid,
        'name': s.name,
        'type': type,
        'from': from,
        'to': to,
        'reason': reason,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

  static Future<void> review(Session s, String id, {required bool approve}) =>
      _col('Leaves').doc(id).update({
        'status': approve ? 'approved' : 'rejected',
        'reviewedBy': s.uid,
        'reviewedAt': FieldValue.serverTimestamp(),
      });
}

/// Pay rates, super admin only.
class SalaryRepo {
  static Stream<List<Doc>> watch() => _docs(_col('Salaries'));

  static Future<void> save(String uid,
          {required double rate, required int sickDays, required double hoursPerDay}) =>
      _col('Salaries')
          .doc(uid)
          .set({'rate': rate, 'sickDays': sickDays, 'hoursPerDay': hoursPerDay});
}
