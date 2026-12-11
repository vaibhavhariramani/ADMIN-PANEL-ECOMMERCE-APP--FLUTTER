/// Local Firebase emulators, for development and the end-to-end tests:
/// `flutter run --dart-define=USE_FIREBASE_EMULATOR=true`.
const useEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');
const emulatorHost = String.fromEnvironment(
  'FIREBASE_EMULATOR_HOST',
  defaultValue: '127.0.0.1',
);

/// A `demo-` project never talks to a real Firebase project.
const emulatorProject = 'demo-ecom';
