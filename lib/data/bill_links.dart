import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Uploads a bill and returns a short link to it. `web/b.html` looks the code
/// up in `ShortLinks`; the unguessable code is what keeps a bill private.
class BillLinks {
  static const _chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789';

  static Future<String> create(String number, Uint8List pdf) async {
    final ref = FirebaseStorage.instance.ref('Bills/$number.pdf');
    await ref.putData(pdf, SettableMetadata(contentType: 'application/pdf'));
    final random = Random.secure();
    final code = List.generate(10, (_) => _chars[random.nextInt(_chars.length)]).join();
    await FirebaseFirestore.instance.collection('ShortLinks').doc(code).set({
      'url': await ref.getDownloadURL(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return 'https://ecom-admin-demo-vh.web.app/b.html?c=$code';
  }
}
