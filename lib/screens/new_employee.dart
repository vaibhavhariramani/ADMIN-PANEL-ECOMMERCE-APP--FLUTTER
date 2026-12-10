import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../firebase_options.dart';
import '../services/image_upload.dart';
import '../widgets/common.dart';

/// Registers a delivery partner: creates their sign-in account and profile.
class NewEmployeeScreen extends StatefulWidget {
  const NewEmployeeScreen({super.key});

  @override
  State<NewEmployeeScreen> createState() => _NewEmployeeScreenState();
}

class _NewEmployeeScreenState extends State<NewEmployeeScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _licence = TextEditingController();
  final _idNumber = TextEditingController();
  final _vehicle = TextEditingController();
  String _role = 'Delivery Partner';
  PickedImage? _photo;
  String? _error;

  static const roles = ['Delivery Partner'];

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _licence, _idNumber, _vehicle]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Creates the Auth user on a secondary Firebase app so the admin stays
  /// signed in, then emails the new user a link to set their own password.
  Future<String> _createAccount(String email) async {
    final app = await Firebase.initializeApp(
      name: 'staff-${DateTime.now().millisecondsSinceEpoch}',
      options: AppFirebaseOptions.web,
    );
    try {
      final auth = FirebaseAuth.instanceFor(app: app);
      if (AppFirebaseOptions.useEmulator) {
        await auth.useAuthEmulator('localhost', 9099);
      }
      final rnd = Random.secure();
      final tempPassword = List.generate(
        24,
        (_) => rnd.nextInt(36).toRadixString(36),
      ).join();
      final cred = await auth.createUserWithEmailAndPassword(
        email: email,
        password: tempPassword,
      );
      await auth.sendPasswordResetEmail(email: email);
      await auth.signOut();
      return cred.user!.uid;
    } finally {
      await app.delete();
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_photo == null) {
      setState(() => _error = 'Add a profile photo.');
      return;
    }
    setState(() => _error = null);
    final ok = await runWithProgress(
      context,
      () async {
        final email = _email.text.trim();
        final uid = await _createAccount(email);
        final photo = await uploadImage(_photo!, 'employee');
        await dataProvider.col(Collections.employee).doc(uid).set({
          'name': _name.text.trim(),
          'mail': email,
          'phone': _phone.text.trim(),
          'role': _role,
          'licence': _licence.text.trim(),
          'adharNO': _idNumber.text.trim(),
          'no': _vehicle.text.trim(),
          'image': photo,
        });
      },
      success: 'Delivery partner registered. A password set-up email was sent.',
    );
    if (ok && mounted) {
      _form.currentState!.reset();
      for (final c in [_name, _email, _phone, _licence, _idNumber, _vehicle]) {
        c.clear();
      }
      setState(() => _photo = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PageHeader('New delivery partner'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: LabeledField(
                                    'Full name',
                                    _name,
                                    validator: requiredField,
                                  ),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: DropdownButtonFormField<String>(
                                      initialValue: _role,
                                      decoration: const InputDecoration(
                                        labelText: 'Role',
                                        border: OutlineInputBorder(),
                                      ),
                                      items: [
                                        for (final r in roles)
                                          DropdownMenuItem(
                                            value: r,
                                            child: Text(r),
                                          ),
                                      ],
                                      onChanged: (v) =>
                                          setState(() => _role = v ?? _role),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: LabeledField(
                                    'Email (sign-in)',
                                    _email,
                                    validator: (v) =>
                                        v != null &&
                                            RegExp(
                                              r'^\S+@\S+\.\S+$',
                                            ).hasMatch(v.trim())
                                        ? null
                                        : 'Enter a valid email',
                                  ),
                                ),
                                Expanded(
                                  child: LabeledField(
                                    'Phone number',
                                    _phone,
                                    validator: requiredField,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: ImagePickBox(
                            label: 'Profile photo',
                            image: _photo,
                            height: 140,
                            onPick: () async {
                              final i = await pickImage();
                              if (i != null) setState(() => _photo = i);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: LabeledField(
                          'Driving licence no.',
                          _licence,
                          validator: requiredField,
                        ),
                      ),
                      Expanded(
                        child: LabeledField('Government ID no.', _idNumber),
                      ),
                      Expanded(
                        child: LabeledField(
                          'Vehicle no.',
                          _vehicle,
                          validator: requiredField,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (_error != null)
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.person_add_alt_1),
                        label: const Text('Register'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
