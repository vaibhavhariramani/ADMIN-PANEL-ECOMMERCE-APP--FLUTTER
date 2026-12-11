import 'package:flutter/material.dart';

import '../core/functions.dart';
import '../core/widgets.dart';
import 'customers.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _title = TextEditingController();
  final _message = TextEditingController();
  final _selected = <String, Customer>{};
  bool _everyone = true;
  String _query = '';
  late final _customers = watchCustomers();

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _title.text.trim();
    final message = _message.text.trim();
    if (title.isEmpty || message.isEmpty) throw FunctionError('Add a title and a message.');
    if (!_everyone && _selected.isEmpty) throw FunctionError('Choose at least one customer.');
    final data = <String, dynamic>{'title': title, 'message': message};
    if (!_everyone) {
      final uids = [
        for (final c in _selected.values)
          if (c.uid.isNotEmpty) c.uid
      ];
      // Without a recipient the server would send to everyone.
      if (uids.isEmpty) throw FunctionError('These customers have no app account.');
      data['audienceUids'] = uids;
    }
    if (!mounted) return;
    if (!await confirm(context,
        title: 'Send notification?',
        message: _everyone
            ? 'Every customer will receive it.'
            : '${_selected.length} selected customer(s) will receive it.',
        action: 'Send')) {
      return;
    }
    await callFunction('sendPushNotification', data);
    if (!mounted) return;
    _title.clear();
    _message.clear();
    setState(_selected.clear);
    toast(context, 'Notification sent');
  }

  @override
  Widget build(BuildContext context) => PageBody(
        maxWidth: 640,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('All customers')),
              ButtonSegment(value: false, label: Text('Choose')),
            ],
            selected: {_everyone},
            onSelectionChanged: (v) => setState(() => _everyone = v.first),
          ),
          const SizedBox(height: 16),
          TextField(
              controller: _title,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Title')),
          TextField(
              controller: _message,
              maxLength: 180,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Message')),
          const SizedBox(height: 8),
          BusyButton(
              label: 'Send', icon: Icons.send_rounded, expand: true, onPressed: _send),
          if (!_everyone) ...[
            SectionTitle('Customers (${_selected.length} selected)'),
            TextField(
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: const InputDecoration(
                  hintText: 'Search', prefixIcon: Icon(Icons.search_rounded)),
            ),
            StreamBuilder<List<Customer>>(
              stream: _customers,
              builder: (context, s) => !s.hasData
                  ? const Skeleton(rows: 4)
                  : Column(children: [
                      for (final c in s.data!.where((c) => c.matches(_query)).take(50))
                        CheckboxListTile(
                          value: _selected.containsKey(c.key),
                          title: Text(c.name),
                          subtitle: Text(c.phone),
                          onChanged: (v) => setState(() => v == true
                              ? _selected[c.key] = c
                              : _selected.remove(c.key)),
                        ),
                    ]),
            ),
          ],
        ]),
      );
}
