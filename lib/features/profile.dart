import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/image_field.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/people.dart';

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String clock(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

TimeOfDay _parse(String s) {
  final parts = s.split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

/// "09:00–18:00", or why not. [weekday] is 1 (Monday) to 7.
String availabilityOn(Object? availability, int weekday) {
  if (availability is! Map) return 'availability not set';
  final slot = availability[weekdays[weekday - 1]];
  return slot is Map ? '${slot['from']}–${slot['to']}' : 'not available';
}

String staffName(Map<String, dynamic> staff, Map<String, dynamic>? profile) {
  for (final v in [profile?['name'], staff['displayName'], staff['email']]) {
    if (v is String && v.isNotEmpty) return v;
  }
  return 'Staff';
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.photo, this.radius = 16});
  final String name;
  final String? photo;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = photo ?? '';
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      foregroundImage: url.isEmpty ? null : NetworkImage(url),
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: radius * 0.85,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.session});
  final Session session;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final _name = TextEditingController(text: widget.session.name);
  late final _profile = ProfileRepo.watch(widget.session.uid);
  late String _photo = widget.session.user.photoURL ?? '';

  /// Edited copy of the saved availability; null until first loaded.
  Map<String, Map<String, String>>? _week;

  Session get s => widget.session;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        imageQuality: 80,
      );
      if (file == null) return;
      final ref = FirebaseStorage.instance.ref('staffphotos/${s.uid}');
      await ref.putData(
        await file.readAsBytes(),
        SettableMetadata(contentType: file.mimeType ?? 'image/jpeg'),
      );
      final url = await ref.getDownloadURL();
      await FirebaseAuth.instance.currentUser!.updatePhotoURL(url);
      await ProfileRepo.save(s.uid, {'photo': url});
      if (mounted) setState(() => _photo = url);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) throw Exception('Enter your name.');
    await FirebaseAuth.instance.currentUser!.updateDisplayName(name);
    await ProfileRepo.save(s.uid, {'name': name});
    if (mounted) toast(context, 'Profile saved');
  }

  Future<void> _saveWeek() async {
    // Make sure the document exists, then replace the whole map so unticked
    // days are really removed.
    await ProfileRepo.save(s.uid, {'name': s.name});
    await ProfileRepo.replaceAvailability(s.uid, _week!);
    if (mounted) toast(context, 'Availability saved');
  }

  Widget _dayRow(String d) {
    final slot = _week![d];
    Widget time(String key) => TextButton(
      onPressed: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: _parse(slot[key]!),
        );
        if (picked != null) setState(() => slot[key] = clock(picked));
      },
      child: Text(slot![key]!),
    );
    return Row(
      children: [
        Checkbox(
          value: slot != null,
          onChanged:
              (v) => setState(
                () =>
                    v == true
                        ? _week![d] = {'from': '09:00', 'to': '18:00'}
                        : _week!.remove(d),
              ),
        ),
        SizedBox(width: 44, child: Text(d)),
        const Spacer(),
        if (slot == null)
          const Padding(padding: EdgeInsets.all(12), child: Text('Off'))
        else ...[
          time('from'),
          const Text('–'),
          time('to'),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: PageBody(
      maxWidth: 560,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(child: Avatar(name: s.name, photo: _photo, radius: 48)),
          TextButton(
            onPressed: _pickPhoto,
            child: const Text('Change profile photo'),
          ),
          Text(s.email, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 10),
          BusyButton(label: 'Save name', expand: true, onPressed: _save),
          const SectionTitle('Availability'),
          StreamBuilder<Map<String, dynamic>>(
            stream: _profile,
            builder: (context, snap) {
              if (snap.hasError) return Text(errorText(snap.error!));
              if (!snap.hasData) return const Skeleton(rows: 3, height: 48);
              _week ??= {
                for (final e
                    in (snap.data!['availability'] as Map? ?? {}).entries)
                  '${e.key}': Map<String, String>.from(e.value as Map),
              };
              return Column(
                children: [
                  for (final d in weekdays) _dayRow(d),
                  const SizedBox(height: 8),
                  BusyButton(
                    label: 'Save availability',
                    outlined: true,
                    expand: true,
                    onPressed: _saveWeek,
                  ),
                ],
              );
            },
          ),
          const SectionTitle('Identity check'),
          IdentityForm(uid: s.uid),
          const SizedBox(height: 24),
          BusyButton(
            label: 'Sign out',
            icon: Icons.logout_rounded,
            outlined: true,
            color: Brand.red,
            expand: true,
            onPressed: () async {
              // This page sits above the sign-in gate, so close it first.
              Navigator.of(context).popUntil((route) => route.isFirst);
              await AuthService.signOut();
            },
          ),
        ],
      ),
    ),
  );
}

/// A manual check by a super admin, not a UIDAI verification. Only the last
/// four digits are typed, and the photo must be of a masked card.
class IdentityForm extends StatefulWidget {
  const IdentityForm({super.key, required this.uid});
  final String uid;

  @override
  State<IdentityForm> createState() => _IdentityFormState();
}

class _IdentityFormState extends State<IdentityForm> {
  late final _identity = IdentityRepo.watch(widget.uid);
  final _address = TextEditingController();
  final _last4 = TextEditingController();
  XFile? _photo;
  bool _consent = false;
  bool _editing = false;

  @override
  void dispose() {
    _address.dispose();
    _last4.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_address.text.trim().length < 10) {
      throw Exception('Enter your full address.');
    }
    if (_last4.text.length != 4) throw Exception('Enter the last 4 digits.');
    if (_photo == null) throw Exception('Add a photo of your masked Aadhaar.');
    if (!_consent) throw Exception('Tick the consent box to continue.');
    await IdentityRepo.photo(widget.uid).putData(
      await _photo!.readAsBytes(),
      SettableMetadata(contentType: _photo!.mimeType ?? 'image/jpeg'),
    );
    await IdentityRepo.submit(
      widget.uid,
      address: _address.text.trim(),
      last4: _last4.text,
    );
    if (mounted) setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>>(
    stream: _identity,
    builder: (context, snap) {
      if (snap.hasError) return Text(errorText(snap.error!));
      if (!snap.hasData) return const Skeleton(rows: 2, height: 48);
      final m = snap.data!;
      final status = '${m['status'] ?? ''}';
      if (status.isNotEmpty && status != 'rejected' && !_editing) {
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Aadhaar ending ${m['last4']}'),
          subtitle: Text('${m['address']}'),
          trailing: StatusChip(status),
          onTap: () => setState(() => _editing = true),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status == 'rejected')
            const Text(
              'Your last submission was rejected. Please send it again.',
              style: TextStyle(color: Brand.red),
            ),
          const Text(
            'Optional. A super admin checks it by hand to confirm your address. '
            'Use a masked Aadhaar (first 8 digits hidden), from the UIDAI website '
            'or app. The photo is deleted once checked.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _address,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Current address'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _last4,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: const InputDecoration(
              labelText: 'Aadhaar: last 4 digits only',
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final file = await pickImage(context, maxWidth: 1400);
              if (file != null && mounted) setState(() => _photo = file);
            },
            icon: Icon(
              _photo == null ? Icons.badge_outlined : Icons.check_rounded,
            ),
            label: Text(
              _photo == null ? 'Add masked card photo' : 'Photo added',
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            onChanged: (v) => setState(() => _consent = v == true),
            title: const Text(
              'The first 8 digits are hidden, and I agree to the store checking and '
              'keeping my address and last 4 digits for employment.',
              style: TextStyle(fontSize: 13),
            ),
          ),
          BusyButton(
            label: 'Submit for checking',
            expand: true,
            onPressed: _submit,
          ),
        ],
      );
    },
  );
}
