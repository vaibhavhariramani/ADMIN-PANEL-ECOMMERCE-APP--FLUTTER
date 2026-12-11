import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/people.dart';
import '../data/repo.dart';
import '../data/salary.dart';
import 'profile.dart';

/// Super admin only: each person's pay for a month, from approved shifts, the
/// roster and approved sick leave.
class SalaryPage extends StatefulWidget {
  const SalaryPage({super.key, required this.session});
  final Session session;

  @override
  State<SalaryPage> createState() => _SalaryPageState();
}

class _SalaryPageState extends State<SalaryPage> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late final _staff = StaffRepo.watch();
  late final _profiles = ProfileRepo.all();
  late final _rates = SalaryRepo.watch();
  late final _shifts = AttendanceRepo.watch(widget.session);
  late final _leaves = LeaveRepo.watch(widget.session);
  late Stream<List<Doc>> _roster = _watchRoster();

  DateTime get _lastDay => DateTime(_month.year, _month.month + 1, 0);
  Stream<List<Doc>> _watchRoster() =>
      RosterRepo.between(dayKey(_month), dayKey(_lastDay));

  void _move(int months) => setState(() {
    _month = DateTime(_month.year, _month.month + months);
    _roster = _watchRoster();
  });

  Future<void> _editRate(
    String uid,
    String name,
    String role,
    Map<String, dynamic>? m,
  ) async {
    final hourly = paidByTheHour(role);
    var rate = '${m?['rate'] ?? ''}';
    var sick = '${m?['sickDays'] ?? 1}';
    var perDay = '${m?['hoursPerDay'] ?? 8}';
    Widget field(String label, String value, ValueChanged<String> onChanged) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
            initialValue: value,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label),
            onChanged: onChanged,
          ),
        );
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Pay for $name'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                field(
                  hourly ? 'Rate per hour (₹)' : 'Monthly salary (₹)',
                  rate,
                  (v) => rate = v,
                ),
                field('Paid sick days per month', sick, (v) => sick = v),
                if (hourly)
                  field('Hours paid per sick day', perDay, (v) => perDay = v),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save'),
              ),
            ],
          ),
    );
    if (ok != true) return;
    try {
      if (asDouble(rate) <= 0) throw Exception('Enter a pay rate above zero.');
      await SalaryRepo.save(
        uid,
        rate: asDouble(rate),
        sickDays: asDouble(sick).round(),
        hoursPerDay: asDouble(perDay),
      );
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  Set<String> _sickDays(List<Doc> leaves, String uid) {
    final days = <String>{};
    for (final d in leaves) {
      final m = d.data()!;
      if (m['uid'] != uid || m['type'] != 'sick' || m['status'] != 'approved') {
        continue;
      }
      var date = DateTime.parse('${m['from']}');
      final to = DateTime.parse('${m['to']}');
      while (!date.isAfter(to)) {
        if (date.month == _month.month && date.year == _month.year) {
          days.add(dayKey(date));
        }
        date = DateTime(date.year, date.month, date.day + 1);
      }
    }
    return days;
  }

  @override
  Widget build(BuildContext context) => PageBody(
    maxWidth: 760,
    child: Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => _move(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Text(
                DateFormat('MMMM yyyy').format(_month),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => _move(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        Expanded(child: _all()),
      ],
    ),
  );

  /// Waits for every input: pay worked out from half the data would be wrong.
  Widget _all() => _need(
    _staff,
    (staff) => _need(
      _profiles,
      (profiles) => _need(
        _rates,
        (rates) => _need(
          _shifts,
          (shifts) => _need(
            _leaves,
            (leaves) => _need(
              _roster,
              key: ValueKey(_month),
              (roster) => _list(staff, profiles, rates, shifts, leaves, roster),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _need<T>(Stream<T> stream, Widget Function(T) build, {Key? key}) =>
      StreamBuilder<T>(
        key: key,
        stream: stream,
        builder:
            (context, s) =>
                s.hasError
                    ? EmptyState(
                      icon: Icons.cloud_off_rounded,
                      title: "Couldn't work out salaries",
                      message: errorText(s.error!),
                    )
                    : s.hasData
                    ? build(s.data as T)
                    : const Skeleton(),
      );

  Widget _list(
    List<Doc> staff,
    List<Doc> profiles,
    List<Doc> rates,
    List<Shift> shifts,
    List<Doc> leaves,
    List<Doc> roster,
  ) {
    final employees =
        staff.where((d) => d.data()!['role'] != 'superadmin').toList();
    if (employees.isEmpty) {
      return const EmptyState(
        icon: Icons.payments_outlined,
        title: 'No employees yet',
      );
    }
    final profile = {for (final p in profiles) p.id: p.data()!};
    final rate = {for (final r in rates) r.id: r.data()!};
    var total = 0.0;
    final cards = <Widget>[];
    for (final d in employees) {
      final role = '${d.data()!['role']}';
      final name = staffName(d.data()!, profile[d.id]);
      final m = rate[d.id];
      final pay = computePay(
        role: role,
        rate: asDouble(m?['rate']),
        paidSickAllowance: asDouble(m?['sickDays'] ?? 1).round(),
        hoursPerDay: asDouble(m?['hoursPerDay'] ?? 8),
        rostered: {
          for (final r in roster)
            if (r.data()!['uid'] == d.id) '${r.data()!['date']}',
        },
        shifts: [
          for (final s in shifts)
            if (s.uid == d.id &&
                s.status != 'rejected' &&
                s.clockIn?.year == _month.year &&
                s.clockIn?.month == _month.month)
              (
                day: dayKey(s.clockIn!),
                hours: s.hours ?? 0,
                approved: s.status == 'approved',
              ),
        ],
        sickDays: _sickDays(leaves, d.id),
        today: dayKey(DateTime.now()),
      );
      if (m != null) total += pay.amount;
      cards.add(
        Card(
          child: ListTile(
            onTap: () => _editRate(d.id, name, role, m),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  m == null ? 'Set pay' : money(pay.amount),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: m == null ? Brand.primary : null,
                  ),
                ),
              ],
            ),
            subtitle: Text(
              [
                '${jobLabel(role)}${m == null ? '' : ' · ${money(asDouble(m['rate']))}${paidByTheHour(role) ? '/h' : '/month'}'}',
                '${pay.hours} h approved · ${pay.worked} days worked of ${pay.rostered} rostered',
                '${pay.paidSick} paid sick · ${pay.unpaid} unpaid days',
                if (pay.awaiting > 0)
                  '⚠ ${pay.awaiting} day(s) have shifts not yet approved',
                if (pay.rostered == 0 && !paidByTheHour(role))
                  '⚠ Not rostered, so no absence is deducted',
              ].join('\n'),
            ),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 32),
      children: [
        Card(
          child: ListTile(
            title: const Text('Total payable'),
            trailing: Text(
              money(total),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        for (final c in cards)
          Padding(padding: const EdgeInsets.only(top: 10), child: c),
      ],
    );
  }
}
