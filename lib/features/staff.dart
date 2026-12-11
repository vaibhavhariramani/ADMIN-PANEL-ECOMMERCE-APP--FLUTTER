import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/functions.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/people.dart';
import '../data/repo.dart';
import 'profile.dart';

class StaffPage extends StatelessWidget {
  const StaffPage({super.key, required this.session});
  final Session session;

  Future<void> _change(BuildContext context, String email, String action) async {
    if (action == 'none' &&
        !await confirm(context,
            title: 'Remove $email?',
            message: 'They will no longer be able to use this panel.',
            action: 'Remove',
            destructive: true)) {
      return;
    }
    try {
      await callFunction('setStaffRole', {'email': email, 'role': action});
      if (context.mounted) toast(context, 'Updated $email');
    } catch (e) {
      if (context.mounted) toast(context, errorText(e), error: true);
    }
  }

  Future<void> _approve(BuildContext context, Doc request) async {
    final m = request.data()!;
    final role = await _pickRole(context, 'Add ${m['name']} as');
    if (role == null) return;
    try {
      await callFunction('setStaffRole', {'email': m['email'], 'role': role});
      await JoinRepo.remove(request.id);
      if (context.mounted) toast(context, '${m['name']} can now use the app');
    } catch (e) {
      if (context.mounted) toast(context, errorText(e), error: true);
    }
  }

  Future<String?> _pickRole(BuildContext context, String title) => showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(title: Text(title), children: [
          for (final e in jobLabels.entries)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(context, e.key), child: Text(e.value)),
        ]),
      );

  Widget _requests(BuildContext context) => StreamBuilder<List<Doc>>(
        stream: JoinRepo.watch(),
        builder: (context, snap) {
          final requests = snap.data ?? const <Doc>[];
          if (requests.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('Waiting to join'),
            for (final r in requests)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${r.data()!['name']}'),
                subtitle: Text('${r.data()!['email']}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: 'Decline',
                      onPressed: () => JoinRepo.remove(r.id),
                      icon: const Icon(Icons.close_rounded)),
                  FilledButton(
                      onPressed: () => _approve(context, r), child: const Text('Add')),
                ]),
              ),
          ]);
        },
      );

  Widget _member(BuildContext context, Doc d) {
    final m = d.data()!;
    final email = '${m['email'] ?? ''}';
    final name = '${m['displayName'] ?? ''}';
    final role = '${m['role'] ?? ''}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Avatar(name: name.isEmpty ? email : name, radius: 22),
      title: Text(name.isEmpty ? email : name,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${jobLabel(role)} · $email'),
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (_) =>
                  _IdentityReview(session: session, uid: d.id, name: name))),
      trailing: d.id == session.uid
          ? const StatusChip('you')
          : PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'none') {
                  await _change(context, email, v);
                } else {
                  final picked = await _pickRole(context, 'Role for $email');
                  if (picked != null && context.mounted) {
                    await _change(context, email, picked);
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'role', child: Text('Change role')),
                PopupMenuItem(value: 'none', child: Text('Remove access')),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Live<List<Doc>>(
          stream: StaffRepo.watch,
          builder: (context, docs) => PageBody(
            maxWidth: 760,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
              _requests(context),
              const SectionTitle('Team'),
              if (docs.isEmpty) const Text('No staff yet'),
              for (final d in docs) _member(context, d),
            ]),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => Navigator.push(
              context, MaterialPageRoute<void>(builder: (_) => const _AddStaff())),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Add staff'),
        ),
      );
}

class _IdentityReview extends StatefulWidget {
  const _IdentityReview({required this.session, required this.uid, required this.name});
  final Session session;
  final String uid;
  final String name;

  @override
  State<_IdentityReview> createState() => _IdentityReviewState();
}

class _IdentityReviewState extends State<_IdentityReview> {
  late final _identity = IdentityRepo.watch(widget.uid);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name.isEmpty ? 'Identity check' : widget.name)),
        body: PageBody(
          maxWidth: 560,
          child: StreamBuilder<Map<String, dynamic>>(
            stream: _identity,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
              if (!snap.hasData) return const Skeleton(rows: 3);
              final m = snap.data!;
              if (m.isEmpty) {
                return const EmptyState(
                    icon: Icons.badge_outlined, title: 'No identity details submitted');
              }
              final pending = m['status'] == 'pending';
              return ListView(padding: const EdgeInsets.all(16), children: [
                Row(children: [
                  Expanded(child: Text('Aadhaar ending ${m['last4']}')),
                  StatusChip('${m['status']}'),
                ]),
                SelectableText('${m['address']}'),
                if (pending) ...[
                  const SizedBox(height: 12),
                  FutureBuilder<String>(
                    future: IdentityRepo.photo(widget.uid).getDownloadURL(),
                    builder: (context, url) => url.hasData
                        ? Image.network(url.data!)
                        : url.hasError
                            ? const Text('Photo unavailable')
                            : const Skeleton(rows: 2),
                  ),
                  const SizedBox(height: 8),
                  const Text('Reject it if more than the last 4 digits are visible.'),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                        child: BusyButton(
                            label: 'Reject',
                            outlined: true,
                            color: Brand.red,
                            onPressed: () => IdentityRepo.review(widget.session, widget.uid,
                                verified: false))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: BusyButton(
                            label: 'Mark verified',
                            onPressed: () => IdentityRepo.review(widget.session, widget.uid,
                                verified: true))),
                  ]),
                ],
              ]);
            },
          ),
        ),
      );
}

class _AddStaff extends StatefulWidget {
  const _AddStaff();

  @override
  State<_AddStaff> createState() => _AddStaffState();
}

class _AddStaffState extends State<_AddStaff> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController(text: _temporaryPassword());
  String _role = 'full_time';

  static String _temporaryPassword() {
    const chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return List.generate(10, (_) => chars[random.nextInt(chars.length)]).join();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final email = _email.text.trim();
    if (_name.text.trim().isEmpty || !email.contains('@')) {
      throw FunctionError('Enter a name and a valid email.');
    }
    if (_password.text.length < 8) {
      throw FunctionError('Use a password of at least 8 characters.');
    }
    final result = await callFunction('createStaffMember', {
      'name': _name.text.trim(),
      'email': email,
      'password': _password.text,
      'role': _role,
    });
    if (!mounted) return;
    final existed = result['existed'] == true;
    final login = 'Email: $email\nTemporary password: ${_password.text}';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Staff added'),
        content: SelectableText(existed
            ? '$email already had an account. They keep their current password.'
            : '$login\n\nShare this with them now. It is not shown again.'),
        actions: [
          if (!existed)
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: login)),
              child: const Text('Copy'),
            ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Add staff')),
        body: PageBody(
          maxWidth: 560,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Full name')),
            const SizedBox(height: 12),
            TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 12),
            TextField(
                controller: _password,
                decoration: const InputDecoration(
                    labelText: 'Temporary password',
                    helperText: 'They can change it with "Forgot password?"')),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Role'),
              items: [
                for (final e in jobLabels.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value))
              ],
              onChanged: (v) => _role = v!,
            ),
            const SizedBox(height: 20),
            BusyButton(label: 'Add to staff', expand: true, onPressed: _add),
          ]),
        ),
      );
}
