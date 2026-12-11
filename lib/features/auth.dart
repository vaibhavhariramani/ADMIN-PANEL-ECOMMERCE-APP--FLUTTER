import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/people.dart';
import '../data/shared_stream.dart';
import 'delete_account.dart';
import 'shell.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const _Splash();
        final user = snapshot.data;
        if (user == null) return const LoginPage();
        return _RoleGate(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

class _RoleGate extends StatefulWidget {
  const _RoleGate({super.key, required this.user});
  final User user;

  @override
  State<_RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<_RoleGate> {
  late Future<Role> _role = _start();

  @override
  void initState() {
    super.initState();
    SharedStream.resetAll();
  }

  /// Opens at once on the saved role, then checks it against the server. Anyone
  /// without a role yet waits for the server.
  Future<Role> _start() async {
    final saved = roleFromClaims((await widget.user.getIdTokenResult()).claims);
    if (saved == Role.none) return _resolve();
    unawaited(_resolve().then((fresh) {
      if (mounted && fresh != saved) {
        setState(() {
          _role = Future.value(fresh);
        });
      }
    }, onError: (Object e) => debugPrint('Role refresh failed: $e')));
    return saved;
  }

  /// Refreshes the token so a just-granted role applies; offline, the cached
  /// token still opens the app.
  Future<Role> _resolve() async {
    IdTokenResult token;
    try {
      token = await widget.user.getIdTokenResult(true);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'network-request-failed') rethrow;
      token = await widget.user.getIdTokenResult();
    }
    return roleFromClaims(token.claims);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Role>(
      future: _role,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const _Splash();
        if (snapshot.hasData && snapshot.data != Role.none) {
          return Shell(session: Session(widget.user, snapshot.data!));
        }
        return Scaffold(
          body: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: snapshot.hasError ? "Couldn't check your access" : 'No access yet',
            message: snapshot.hasError
                ? errorText(snapshot.error!)
                : '${widget.user.email} is not on the staff list yet. Request access, then check again once a super admin has added you.',
            action: Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
              if (!snapshot.hasError) _AccessRequest(widget.user),
              OutlinedButton(onPressed: AuthService.signOut, child: const Text('Sign out')),
              FilledButton(
                  onPressed: () => setState(() => _role = _resolve()),
                  child: const Text('Check again')),
              BusyButton(
                  label: 'Delete account',
                  outlined: true,
                  onPressed: () => confirmAndDeleteAccount(context)),
            ]),
          ),
        );
      },
    );
  }
}

class _AccessRequest extends StatefulWidget {
  const _AccessRequest(this.user);
  final User user;

  @override
  State<_AccessRequest> createState() => _AccessRequestState();
}

class _AccessRequestState extends State<_AccessRequest> {
  late final _mine = JoinRepo.mine(widget.user.uid);

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>>(
        stream: _mine,
        builder: (context, s) => s.data?.isNotEmpty == true
            ? const StatusChip('pending')
            : BusyButton(
                label: 'Request access',
                onPressed: () => JoinRepo.request(
                    widget.user.uid,
                    widget.user.displayName ?? widget.user.email ?? 'New person',
                    widget.user.email ?? ''),
              ),
      );
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _Logo(),
            SizedBox(height: 24),
            CircularProgressIndicator(strokeWidth: 3),
          ]),
        ),
      );
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          color: Brand.primary,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 36),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _hidden = true;
  bool _creating = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    if (_creating) {
      await AuthService.signUp(_name.text.trim(), _email.text.trim(), _password.text);
    } else {
      await AuthService.signInWithEmail(_email.text.trim(), _password.text);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      toast(context, 'Type your email above first.');
      return;
    }
    try {
      await AuthService.sendPasswordReset(email);
      if (mounted) toast(context, 'If $email has an account, a reset link is on its way.');
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Center(child: _Logo()),
                    const SizedBox(height: 20),
                    Text('Ecom Store',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(_creating ? 'Create your staff account' : 'Staff sign in',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 28),
                    if (_creating) ...[
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Full name'),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                          labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
                      validator: (v) =>
                          (v ?? '').contains('@') ? null : 'Enter a valid email',
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidden,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _hidden ? 'Show password' : 'Hide password',
                          icon: Icon(_hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _hidden = !_hidden),
                        ),
                      ),
                      validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                          onPressed: _reset, child: const Text('Forgot password?')),
                    ),
                    // A new key per mode so the spinner never carries over.
                    BusyButton(
                        key: ValueKey(_creating),
                        label: _creating ? 'Create account' : 'Sign in',
                        onPressed: _signIn,
                        expand: true),
                    TextButton(
                        onPressed: () => setState(() => _creating = !_creating),
                        child: Text(_creating
                            ? 'I already have an account'
                            : 'New staff? Create an account')),
                    const SizedBox(height: 12),
                    BusyButton(
                      label: 'Continue with Google',
                      icon: Icons.account_circle_outlined,
                      outlined: true,
                      expand: true,
                      onPressed: AuthService.signInWithGoogle,
                    ),
                    // Required beside Google sign-in on iOS (guideline 4.8).
                    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) ...[
                      const SizedBox(height: 12),
                      BusyButton(
                        label: 'Sign in with Apple',
                        icon: Icons.apple,
                        color: theme.brightness == Brightness.dark
                            ? const Color(0xFF3A3A3C)
                            : Colors.black,
                        expand: true,
                        onPressed: AuthService.signInWithApple,
                      ),
                    ],
                    TextButton(
                        onPressed: () => openPrivacyPolicy(context),
                        child: const Text('Privacy policy')),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
