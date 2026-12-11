import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

import 'emulator.dart';

class FunctionError implements Exception {
  FunctionError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Calls a callable Cloud Function over HTTPS with the user's ID token.
Future<Map<String, dynamic>> callFunction(
  String name, [
  Map<String, dynamic> data = const {},
]) async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  final response = await http
      .post(
        Uri.parse(
          useEmulator
              ? 'http://$emulatorHost:5001/$emulatorProject/us-central1/$name'
              : 'https://us-central1-${Firebase.app().options.projectId}.cloudfunctions.net/$name',
        ),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'data': data}),
      )
      .timeout(const Duration(seconds: 30));
  Map<String, dynamic> body;
  try {
    body = jsonDecode(response.body) as Map<String, dynamic>;
  } on FormatException {
    // A function that isn't deployed answers with an HTML 404 page.
    throw FunctionError('Server function "$name" is unavailable (${response.statusCode}).');
  }
  if (response.statusCode != 200 || body['error'] != null) {
    throw FunctionError('${body['error']?['message'] ?? 'Request failed.'}');
  }
  return (body['result'] as Map<String, dynamic>?) ?? {};
}
