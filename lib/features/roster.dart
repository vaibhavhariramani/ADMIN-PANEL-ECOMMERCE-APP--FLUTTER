import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/people.dart';
import '../data/repo.dart';
import 'profile.dart';

/// The weekly timetable. Managers edit it; everyone else reads it.
class RosterPage extends StatefulWidget {
  const RosterPage({super.key, required this.session});
  final Session session;

  @override
  State<RosterPage> createState() => _RosterPageState();
}

class _RosterPageState extends State<RosterPage> {
  late DateTime _monday = _mondayOf(DateTime.now());
  late Stream<List<Doc>> _week = _watch();

  Session get s => widget.session;

  static DateTime _mondayOf(DateTime d) =>
      DateTime(d.year, d.month, d.day - d.weekday + 1);
  DateTime _date(int offset) =>
      DateTime(_monday.year, _monday.month, _monday.day + offset);
  Stream<List<Doc>> _watch() =>
      RosterRepo.between(dayKey(_date(0)), dayKey(_date(6)));

  void _move(int weeks) => setState(() {
    _monday = _date(weeks * 7);
    _week = _watch();
  });

  Future<void> _copyLastWeek() async {
    final last =
        await RosterRepo.between(dayKey(_date(-7)), dayKey(_date(-1))).first;
    if (last.isEmpty) throw Exception('Last week has no roster.');
    await RosterRepo.copy(last, (date) {
      final d = DateTime.parse(date);
      return dayKey(DateTime(d.year, d.month, d.day + 7));
    });
  }

  Future<void> _add(DateTime date) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddShift(date: date),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return PageBody(
      maxWidth: 760,
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous week',
                onPressed: () => _move(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  '${day(_date(0))} – ${day(_date(6))}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Next week',
                onPressed: () => _move(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          Expanded(
            child: StreamBuilder<List<Doc>>(
              // A new key per week drops the previous week's data at once.
              key: ValueKey(_monday),
              stream: _week,
              builder: (context, snap) {
                if (snap.hasError) {
                  return EmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: "Couldn't load the roster",
                    message: errorText(snap.error!),
                  );
                }
                if (!snap.hasData) return const Skeleton();
                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 32),
                  children: [
                    if (s.isManager && snap.data!.isEmpty)
                      BusyButton(
                        label: "Copy last week's roster",
                        icon: Icons.copy_rounded,
                        outlined: true,
                        expand: true,
                        onPressed: _copyLastWeek,
                      ),
                    for (var i = 0; i < 7; i++) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 14, bottom: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                DateFormat('EEEE, d MMM').format(_date(i)),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (s.isManager)
                              TextButton.icon(
                                onPressed: () => _add(_date(i)),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Add'),
                              ),
                          ],
                        ),
                      ),
                      ..._day(snap.data!, dayKey(_date(i)), muted),
                      const Divider(),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _day(List<Doc> week, String key, Color muted) {
    final entries =
        week.where((d) => d.data()!['date'] == key).toList()..sort(
          (a, b) => '${a.data()!['start']}'.compareTo('${b.data()!['start']}'),
        );
    if (entries.isEmpty) {
      return [Text('Nobody rostered', style: TextStyle(color: muted))];
    }
    return [
      for (final e in entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            '${e.data()!['name']}${e.data()!['uid'] == s.uid ? ' (you)' : ''}',
            style: TextStyle(
              fontWeight: e.data()!['uid'] == s.uid ? FontWeight.w700 : null,
              color: e.data()!['uid'] == s.uid ? Brand.primary : null,
            ),
          ),
          subtitle: Text('${e.data()!['start']} – ${e.data()!['end']}'),
          trailing:
              s.isManager
                  ? IconButton(
                    tooltip: 'Remove shift',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () async {
                      try {
                        await RosterRepo.remove(e.id);
                      } catch (err) {
                        if (mounted) {
                          toast(context, errorText(err), error: true);
                        }
                      }
                    },
                  )
                  : null,
        ),
    ];
  }
}

class _AddShift extends StatefulWidget {
  const _AddShift({required this.date});
  final DateTime date;

  @override
  State<_AddShift> createState() => _AddShiftState();
}

class _AddShiftState extends State<_AddShift> {
  late final _staff = StaffRepo.watch();
  late final _profiles = ProfileRepo.all();
  String? _uid;
  String _name = '';
  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 18, minute: 0);

  Widget _time(
    String label,
    TimeOfDay value,
    ValueChanged<TimeOfDay> onPicked,
  ) => OutlinedButton(
    onPressed: () async {
      final picked = await showTimePicker(context: context, initialTime: value);
      if (picked != null) setState(() => onPicked(picked));
    },
    child: Text('$label ${clock(value)}'),
  );

  Future<void> _save() async {
    if (_uid == null) throw Exception('Choose a person.');
    if (clock(_end).compareTo(clock(_start)) <= 0) {
      throw Exception('The shift must end after it starts.');
    }
    await RosterRepo.set(
      uid: _uid!,
      name: _name,
      date: dayKey(widget.date),
      start: clock(_start),
      end: clock(_end),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: StreamBuilder<List<Doc>>(
        stream: _staff,
        builder:
            (context, staff) => StreamBuilder<List<Doc>>(
              stream: _profiles,
              builder: (context, profiles) {
                if (!staff.hasData) {
                  return staff.hasError
                      ? Text(errorText(staff.error!))
                      : const Skeleton(rows: 2);
                }
                final byId = {
                  for (final p in profiles.data ?? <Doc>[]) p.id: p.data()!,
                };
                String nameOf(Doc d) => staffName(d.data()!, byId[d.id]);
                String free(String uid) => availabilityOn(
                  byId[uid]?['availability'],
                  widget.date.weekday,
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Add shift · ${day(widget.date)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _uid,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Person'),
                      items: [
                        for (final d in staff.data!)
                          DropdownMenuItem(
                            value: d.id,
                            child: Text(
                              '${nameOf(d)} · ${free(d.id)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        _uid = v;
                        _name = nameOf(
                          staff.data!.firstWhere((d) => d.id == v),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _time('From', _start, (t) => _start = t),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: _time('To', _end, (t) => _end = t)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    BusyButton(
                      label: 'Add to roster',
                      expand: true,
                      onPressed: _save,
                    ),
                  ],
                );
              },
            ),
      ),
    ),
  );
}
