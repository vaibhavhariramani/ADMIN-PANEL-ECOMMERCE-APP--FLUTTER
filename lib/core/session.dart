import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

enum Role { superAdmin, manager, employee, none }

/// `Staff/{uid}.role` values. The employment type only matters for pay; what a
/// person may do comes from [Role].
const jobLabels = {
  'full_time': 'Full-time',
  'part_time': 'Part-time',
  'seasonal': 'Seasonal',
  'manager': 'Store manager',
  'superadmin': 'Super admin',
};

/// `employee` is what the first version of the panel stored.
String jobLabel(String role) => jobLabels[role] ?? (role == 'employee' ? 'Full-time' : role);

/// Roles come only from custom claims, the same thing the security rules read.
Role roleFromClaims(Map<String, dynamic>? claims) {
  if (claims?['admin'] == true) return Role.superAdmin;
  if (claims?['staff'] == true) {
    return claims?['manager'] == true ? Role.manager : Role.employee;
  }
  return Role.none;
}

class Session {
  const Session(this.user, this.role);
  final User user;
  final Role role;

  bool get isAdmin => role == Role.superAdmin;
  /// Sales figures and the roster are for super admins and store managers.
  bool get isManager => isAdmin || role == Role.manager;
  String get uid => user.uid;
  String get email => user.email ?? '';
  String get name {
    final n = user.displayName?.trim() ?? '';
    if (n.isNotEmpty) return n;
    return email.isNotEmpty ? email.split('@').first : 'Staff';
  }
}

class AuthService {
  static final _auth = FirebaseAuth.instance;

  static Future<void>? _google;

  /// Set up on first use rather than holding up app start.
  static Future<void> _googleReady() => _google ??= GoogleSignIn.instance.initialize();

  static Future<void> signInWithEmail(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  static Future<void> signUp(String name, String email, String password) async {
    final created = await _auth.createUserWithEmailAndPassword(
        email: email, password: password);
    await created.user?.updateDisplayName(name);
  }

  static Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  static Future<void> signInWithGoogle() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
      return;
    }
    await _googleReady();
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
  }

  static AppleAuthProvider get _apple => AppleAuthProvider()
    ..addScope('email')
    ..addScope('name');

  static Future<void> signInWithApple() => _auth.signInWithProvider(_apple);

  /// Apple requires its tokens to be revoked when an account is deleted.
  static Future<void> revokeAppleAccess() async {
    final user = _auth.currentUser;
    final usesApple =
        user?.providerData.any((p) => p.providerId == 'apple.com') ?? false;
    if (!usesApple || kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    final result = await user!.reauthenticateWithProvider(_apple);
    final code = result.additionalUserInfo?.authorizationCode;
    if (code != null) await _auth.revokeTokenWithAuthorizationCode(code);
  }

  static Future<void> signOut() async {
    if (!kIsWeb) {
      try {
        await _googleReady();
        await GoogleSignIn.instance.signOut();
      } catch (e) {
        debugPrint('Google sign-out failed: $e');
      }
    }
    await _auth.signOut();
  }
}
