import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/people.dart';

/// Employees ask for leave; a super admin approves it.
class LeaveList extends StatelessWidget {
  const LeaveList({super.key, required this.session});
  final Session session;

  Future<void> _request(BuildContext context) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, now.month - 1),
      lastDate: DateTime(now.year + 1, now.month),
    );
    if (range == null || !context.mounted) return;
    final type = await showDialog<String>(
      context: context,
      builder:
          (context) => SimpleDialog(
            title: const Text('Type of leave'),
            children: [
              for (final (value, label) in const [
                ('sick', 'Sick leave'),
                ('unpaid', 'Other leave'),
              ])
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, value),
                  child: Text(label),
                ),
            ],
          ),
    );
    if (type == null || !context.mounted) return;
    final reason = await askText(
      context,
      title: 'Reason',
      label: 'Reason (optional)',
      action: 'Send request',
    );
    if (reason == null) return;
    try {
      await LeaveRepo.request(
        session,
        type: type,
        from: dayKey(range.start),
        to: dayKey(range.end),
        reason: reason,
      );
    } catch (e) {
      if (context.mounted) toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (!session.isAdmin)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: BusyButton(
            label: 'Request leave',
            icon: Icons.event_busy_outlined,
            expand: true,
            onPressed: () => _request(context),
          ),
        ),
      Expanded(
        child: Live<List<Doc>>(
          stream: () => LeaveRepo.watch(session),
          builder:
              (context, docs) => CardList<Doc>(
                items: docs,
                empty: const EmptyState(
                  icon: Icons.event_available_outlined,
                  title: 'No leave requests',
                ),
                itemBuilder: (context, d) {
                  final m = d.data()!;
                  final status = '${m['status']}';
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${session.isAdmin ? '${m['name']} · ' : ''}'
                                  '${m['type'] == 'sick' ? 'Sick leave' : 'Other leave'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              StatusChip(status),
                            ],
                          ),
                          Text(
                            m['from'] == m['to']
                                ? '${m['from']}'
                                : '${m['from']} to ${m['to']}',
                          ),
                          if ('${m['reason'] ?? ''}'.isNotEmpty)
                            Text('${m['reason']}'),
                          if (session.isAdmin && status == 'pending')
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: BusyButton(
                                      label: 'Reject',
                                      outlined: true,
                                      color: Brand.red,
                                      onPressed:
                                          () => LeaveRepo.review(
                                            session,
                                            d.id,
                                            approve: false,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: BusyButton(
                                      label: 'Approve',
                                      onPressed:
                                          () => LeaveRepo.review(
                                            session,
                                            d.id,
                                            approve: true,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
        ),
      ),
    ],
  );
}
