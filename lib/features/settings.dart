import 'package:flutter/material.dart';

import '../core/prefs.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/repo.dart';
import 'delete_account.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.session});
  final Session session;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _store = TextEditingController();
  final _address = TextEditingController();
  bool _storeLoaded = false;

  @override
  void initState() {
    super.initState();
    StoreRepo.load().then((s) {
      if (!mounted) return;
      setState(() {
        _store.text = s.name;
        _address.text = s.address;
        _storeLoaded = true;
      });
    });
  }

  @override
  void dispose() {
    _store.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _deleteAccount() async {
    await confirmAndDeleteAccount(context);
  }

  @override
  Widget build(BuildContext context) {
    Widget card(List<Widget> children) => Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        );
    return PageBody(
      maxWidth: 640,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.session.isAdmin) ...[
          const SectionTitle('Store (printed on invoices)'),
          card(!_storeLoaded
              ? [const Center(child: CircularProgressIndicator())]
              : [
                  TextField(
                      controller: _store,
                      decoration: const InputDecoration(labelText: 'Store name')),
                  const SizedBox(height: 12),
                  TextField(
                      controller: _address,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Address')),
                  const SizedBox(height: 12),
                  BusyButton(
                    label: 'Save store details',
                    onPressed: () async {
                      await StoreRepo.save(_store.text.trim(), _address.text.trim());
                      if (context.mounted) toast(context, 'Store details saved');
                    },
                  ),
                ]),
        ],
        const SectionTitle('Appearance'),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.mode,
          builder: (context, mode, _) => SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('System')),
              ButtonSegment(value: ThemeMode.light, label: Text('Light')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
            ],
            selected: {mode},
            onSelectionChanged: (v) => ThemeController.set(v.first),
          ),
        ),
        const SectionTitle('Account'),
        TextButton(
            onPressed: () => openPrivacyPolicy(context),
            child: const Text('Privacy policy')),
        BusyButton(
            label: 'Sign out',
            icon: Icons.logout_rounded,
            outlined: true,
            onPressed: AuthService.signOut),
        const SizedBox(height: 12),
        BusyButton(
            label: 'Delete account',
            outlined: true,
            color: Brand.red,
            onPressed: _deleteAccount),
      ]),
    );
  }
}
