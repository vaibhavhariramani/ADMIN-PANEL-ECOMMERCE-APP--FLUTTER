import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'day_book.dart';
import 'invoice.dart';

/// Takings, for super admins and store managers.
class SalesPage extends StatefulWidget {
  const SalesPage({super.key});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  late DateTime _date = _today;
  late Stream<List<Doc>> _bills = BillRepo.walkInOn(_date);

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void _show(DateTime date) => setState(() {
        _date = date;
        _bills = BillRepo.walkInOn(date);
      });

  Future<void> _pick() async {
    final picked = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(2020),
        lastDate: _today);
    if (picked != null) _show(picked);
  }

  Widget _dateBar() => Row(children: [
        IconButton(
            tooltip: 'Previous day',
            onPressed: () => _show(DateTime(_date.year, _date.month, _date.day - 1)),
            icon: const Icon(Icons.chevron_left_rounded)),
        Expanded(
          child: TextButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(isToday(_date) ? 'Today · ${day(_date)}' : '${day(_date)} ${_date.year}'),
          ),
        ),
        IconButton(
            tooltip: 'Next day',
            onPressed: _date.isBefore(_today)
                ? () => _show(DateTime(_date.year, _date.month, _date.day + 1))
                : null,
            icon: const Icon(Icons.chevron_right_rounded)),
      ]);

  Future<void> _open(BuildContext context, Doc doc) async {
    try {
      final lines = await BillRepo.walkInLines(doc.id);
      if (!context.mounted) return;
      if (lines.isEmpty) {
        toast(context, 'Item details were not saved for this older bill.');
        return;
      }
      final m = doc.data()!;
      await showInvoice(
        context,
        number: doc.id,
        lines: lines,
        phone: '${m['phone'] ?? ''}',
        date: bookingDate(m['booking']),
        cardId: '${m['cardId'] ?? ''}',
        points: asDouble(m['pointsAwarded']).round(),
      );
    } catch (e) {
      if (context.mounted) toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => PageBody(
        maxWidth: 760,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          _dateBar(),
          const SizedBox(height: 8),
          DayBookCard(key: ValueKey(_date), date: _date),
          const SectionTitle('Shop bills'),
          StreamBuilder<List<Doc>>(
            key: ValueKey(_date),
            stream: _bills,
            builder: (context, snap) {
              if (snap.hasError) return Text(errorText(snap.error!));
              final docs = snap.data;
              if (docs == null) return const Skeleton(rows: 4);
              if (docs.isEmpty) return const Text('No shop sales on this day');
              return Column(children: [
                for (final doc in docs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: Text(money(asDouble(doc.data()!['total'])),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([
                      time(bookingDate(doc.data()!['booking'])),
                      if ('${doc.data()!['phone'] ?? ''}'.isNotEmpty)
                        '${doc.data()!['phone']}',
                    ].join(' · ')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _open(context, doc),
                  ),
              ]);
            },
          ),
        ]),
      );
}
