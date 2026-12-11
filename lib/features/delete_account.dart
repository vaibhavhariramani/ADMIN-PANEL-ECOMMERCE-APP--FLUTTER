import 'package:flutter/material.dart';

import '../core/functions.dart';
import '../core/session.dart';
import '../core/widgets.dart';

Future<void> confirmAndDeleteAccount(BuildContext context) async {
  final typed = await askText(context,
      title: 'Delete your account?',
      label: 'Type DELETE. This also removes your shop app login.',
      action: 'Delete account');
  if (typed != 'DELETE') return;
  await AuthService.revokeAppleAccess();
  await callFunction('deleteAccount');
  await AuthService.signOut();
}
