import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'leave.dart';

class AttendancePage extends StatelessWidget {
  const AttendancePage({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) {
    final shifts = Live<List<Shift>>(
      stream: () => AttendanceRepo.watch(session),
      builder: (context, shifts) =>
          session.isAdmin ? _admin(context, shifts) : _employee(context, shifts),
    );
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        const TabBar(tabs: [Tab(text: 'Shifts'), Tab(text: 'Leave')]),
        Expanded(
            child: TabBarView(children: [shifts, LeaveList(session: session)])),
      ]),
    );
  }

  Widget _admin(BuildContext context, List<Shift> shifts) {
    Widget list(String empty, bool Function(Shift) test) => CardList<Shift>(
          items: shifts.where(test).toList(),
          empty: EmptyState(icon: Icons.schedule_rounded, title: empty),
          itemBuilder: (context, s) => _ShiftCard(shift: s, session: session),
        );
    final pending = shifts.where((s) => s.status == 'pending').length;
    final open = shifts.where((s) => s.status == 'open').length;
    return DefaultTabController(
      length: 3,
      child: Column(children: [
        TabBar(tabs: [
          Tab(text: 'To approve ($pending)'),
          Tab(text: 'On shift ($open)'),
          const Tab(text: 'History'),
        ]),
        Expanded(
          child: TabBarView(children: [
            list('No shifts waiting for approval', (s) => s.status == 'pending'),
            list('Nobody is clocked in', (s) => s.status == 'open'),
            list('No history yet',
                (s) => s.status == 'approved' || s.status == 'rejected'),
          ]),
        ),
      ]),
    );
  }

  Widget _employee(BuildContext context, List<Shift> shifts) {
    final open = shifts.where((s) => s.status == 'open').firstOrNull;
    final theme = Theme.of(context);
    return PageBody(
      maxWidth: 760,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Icon(open == null ? Icons.wb_sunny_outlined : Icons.timelapse_rounded,
                  size: 44, color: open == null ? Brand.primary : Brand.green),
              const SizedBox(height: 10),
              Text(open == null ? 'You are clocked out' : 'On shift since ${time(open.clockIn)}',
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 18),
              BusyButton(
                // A new key per state so the spinner never carries over.
                key: ValueKey(open?.id),
                label: open == null ? 'Clock in' : 'Clock out',
                icon: open == null ? Icons.login_rounded : Icons.logout_rounded,
                color: open == null ? Brand.green : Brand.red,
                expand: true,
                onPressed: open == null
                    ? () => AttendanceRepo.clockIn(session)
                    : open.clockIn == null
                        ? null
                        : () => AttendanceRepo.clockOut(open),
              ),
            ]),
          ),
        ),
        const SectionTitle('My shifts'),
        for (final s in shifts.where((s) => s.status != 'open'))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ShiftCard(shift: s, session: session),
          ),
      ]),
    );
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard({required this.shift, required this.session});
  final Shift shift;
  final Session session;

  @override
  Widget build(BuildContext context) {
    final s = shift;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(session.isAdmin ? s.name : day(s.clockIn),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            StatusChip(s.status == 'open' ? 'on shift' : s.status),
          ]),
          const SizedBox(height: 6),
          Text('${session.isAdmin ? '${day(s.clockIn)} · ' : ''}'
              '${time(s.clockIn)} – ${s.clockOut == null ? 'now' : time(s.clockOut)}'
              '${s.hours == null ? '' : ' · ${s.hours!.toStringAsFixed(2)} h'}'),
          if (s.rejectionReason.isNotEmpty) Text('Reason: ${s.rejectionReason}'),
          if (session.isAdmin && s.status == 'pending') ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: BusyButton(
                  label: 'Reject',
                  outlined: true,
                  color: Brand.red,
                  onPressed: () async {
                    final reason = await askText(context,
                        title: 'Reject shift', label: 'Reason (optional)', action: 'Reject');
                    if (reason != null) {
                      await AttendanceRepo.review(session, s.id,
                          approve: false, reason: reason);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BusyButton(
                  label: 'Approve',
                  color: Brand.green,
                  icon: Icons.check_rounded,
                  onPressed: () => AttendanceRepo.review(session, s.id, approve: true),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
