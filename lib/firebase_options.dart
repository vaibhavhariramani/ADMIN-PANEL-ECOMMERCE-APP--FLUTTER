import 'package:firebase_core/firebase_core.dart';

/// Firebase web configuration, read at build time from `--dart-define` values
/// so that no project keys are committed to the repository.
///
/// Put your values in `firebase.env.json` (see `firebase.env.example.json`)
/// and run `flutter run -d chrome --dart-define-from-file=firebase.env.json`.
class AppFirebaseOptions {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const _storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const _measurementId = String.fromEnvironment(
    'FIREBASE_MEASUREMENT_ID',
  );

  /// When true, the app talks to the local Firebase Emulator Suite instead of
  /// a real project. Useful for development, demos and screenshots.
  static const useEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');

  static bool get isConfigured =>
      useEmulator ||
      (_apiKey.isNotEmpty && _appId.isNotEmpty && _projectId.isNotEmpty);

  static FirebaseOptions get web {
    if (useEmulator && _apiKey.isEmpty) {
      return const FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: '1:000000000000:web:0000000000000000',
        messagingSenderId: '000000000000',
        projectId: 'demo-ecom',
        authDomain: 'demo-ecom.firebaseapp.com',
        storageBucket: 'demo-ecom.appspot.com',
      );
    }
    return FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
      authDomain: _authDomain.isEmpty ? null : _authDomain,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
      measurementId: _measurementId.isEmpty ? null : _measurementId,
    );
  }
}
