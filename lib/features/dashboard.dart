import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/format.dart';
import '../core/look.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'day_book.dart';
import 'orders.dart' show customerName;
import 'shell.dart';

/// Home: a greeting with the billing shortcut, the day's numbers, a week of
/// sales, what needs attention, and every tool as an illustrated tile.
class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.session,
    required this.onNavigate,
  });
  final Session session;
  final ValueChanged<Section> onNavigate;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Session get s => widget.session;

  static DateTime get _weekStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day - 6);
  }

  // Several cards read each query, and cards lower down are built only when
  // scrolled to, so each query is shared and replays its latest value.
  final _shared = <_Replay<Object?>>[];
  Stream<T> _share<T>(Stream<T> source) {
    final r = _Replay<T>(source);
    _shared.add(r);
    return r.stream;
  }

  late final _requests = _share(BillRepo.requests(s));
  late final _shifts = _share(AttendanceRepo.watch(s));
  late final _products = ProductRepo.watch();
  late final _orders = s.isAdmin ? _share(OrderRepo.watch(limit: 100)) : null;
  late final _week = s.isManager ? _share(BillRepo.walkInSince(_weekStart)) : null;

  @override
  void dispose() {
    for (final r in _shared) {
      r.close();
    }
    super.dispose();
  }

  void _go(Section to) => widget.onNavigate(to);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 860;
      final pad = wide ? 24.0 : 14.0;
      final tools = [
        for (final sec in Section.values)
          if (sec != Section.home && sec.allows(s)) sec,
      ];
      return PageBody(
        maxWidth: 1240,
        child: ListView(
          padding: EdgeInsets.fromLTRB(pad, pad, pad, 40),
          children: [
            _Hero(session: s, wide: wide, onBill: () => _go(Section.billing),
                onSecondary: () => _go(s.isAdmin ? Section.orders : Section.attendance)),
            const SizedBox(height: 18),
            _kpis(wide),
            if (s.isManager) ...[
              const SizedBox(height: 18),
              _pair(
                wide,
                _Panel(
                  title: 'Sales, last 7 days',
                  action: TextButton(
                      onPressed: () => _go(Section.sales), child: const Text('Details')),
                  child: _WeekChart(shop: _week!, online: _orders),
                ),
                _Panel(
                  title: "Today's accounts · ${day(DateTime.now())}",
                  // Keyed by date so the query moves on after midnight.
                  bare: true,
                  child: DayBookCard(
                      date: DateTime.now(), key: ValueKey(day(DateTime.now()))),
                ),
                flex: (3, 2),
              ),
            ],
            const SizedBox(height: 18),
            _pair(
              wide,
              _Panel(title: 'Needs attention', child: _attention()),
              s.isAdmin
                  ? _Panel(
                      title: 'Latest online orders',
                      action: TextButton(
                          onPressed: () => _go(Section.orders),
                          child: const Text('View all')),
                      child: _recentOrders(),
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            for (final group in SectionLook.groups)
              if (tools.any((t) => t.look.group == group)) ...[
                _GroupTitle(group),
                _ToolGrid(
                  sections: [for (final t in tools) if (t.look.group == group) t],
                  wide: wide,
                  onOpen: _go,
                ),
              ],
          ],
        ),
      );
    });
  }

  /// Two panels side by side when there's room, stacked otherwise.
  Widget _pair(bool wide, Widget a, Widget? b, {(int, int) flex = (1, 1)}) {
    if (b == null) return a;
    if (!wide) return Column(children: [a, const SizedBox(height: 18), b]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(flex: flex.$1, child: a),
      const SizedBox(width: 18),
      Expanded(flex: flex.$2, child: b),
    ]);
  }

  Widget _kpis(bool wide) {
    final pending = s.isAdmin ? 'Bills to approve' : 'My pending bills';
    final tiles = <Widget>[
      if (s.isManager)
        _Kpi<List<Doc>>(
          label: "Today's shop sales",
          icon: Icons.currency_rupee_rounded,
          color: Section.sales.color,
          stream: _week,
          value: (d) => money(_dayTotal(d, 0)),
          note: (d) => _versusYesterday(_dayTotal(d, 0), _dayTotal(d, 1)),
          onTap: () => _go(Section.sales),
        ),
      if (s.isManager)
        _Kpi<List<Doc>>(
          label: 'Shop bills today',
          icon: Icons.receipt_long_rounded,
          color: Section.billing.color,
          stream: _week,
          value: (d) => '${_onDay(d, 0).length}',
          note: (d) => '${_onDay(d, 1).length} yesterday',
          onTap: () => _go(Section.sales),
        ),
      if (s.isAdmin)
        _Kpi<List<Doc>>(
          label: 'New online orders',
          icon: Icons.local_shipping_rounded,
          color: Section.orders.color,
          stream: _orders,
          value: (d) =>
              '${d.where((e) => e.data()!['status'] == 'Order Placed').length}',
          note: (d) => 'waiting to be accepted',
          onTap: () => _go(Section.orders),
        ),
      if (!s.isAdmin)
        _Kpi<List<Shift>>(
          label: 'My shift',
          icon: Icons.schedule_rounded,
          color: Section.attendance.color,
          stream: _shifts,
          value: (r) => r.any((e) => e.status == 'open') ? 'On' : 'Off',
          note: (r) => r.any((e) => e.status == 'open') ? 'clocked in' : 'tap to clock in',
          onTap: () => _go(Section.attendance),
        ),
      _Kpi<List<InvoiceRequest>>(
        label: pending,
        icon: Icons.fact_check_rounded,
        color: Section.bills.color,
        stream: _requests,
        value: (r) => '${r.where((e) => e.status == 'pending').length}',
        onTap: () => _go(Section.bills),
      ),
      if (s.isAdmin)
        _Kpi<List<Shift>>(
          label: 'Shifts to approve',
          icon: Icons.schedule_rounded,
          color: Section.attendance.color,
          stream: _shifts,
          value: (r) => '${r.where((e) => e.status == 'pending').length}',
          onTap: () => _go(Section.attendance),
        ),
      _Kpi<List<Product>>(
        label: 'Low stock',
        icon: Icons.inventory_2_rounded,
        color: Brand.red,
        stream: _products,
        value: (p) => '${p.where((e) => e.isLowStock).length}',
        note: (p) => 'of ${p.length} products',
        onTap: () => _go(Section.products),
      ),
    ];
    // Even rows: 3 a row for 3 or 6 tiles, 4 for 4, 2 a row on phones.
    final perRow = !wide ? 2 : tiles.length % 3 == 0 ? 3 : 4;
    return GridView(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: perRow,
        mainAxisExtent: 128,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: tiles,
    );
  }

  static List<Doc> _onDay(List<Doc> docs, int daysAgo) {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day - daysAgo);
    final to = DateTime(now.year, now.month, now.day - daysAgo + 1);
    return [
      for (final d in docs)
        if (bookingDate(d.data()!['booking']) case final at?
            when !at.isBefore(from) && at.isBefore(to))
          d,
    ];
  }

  static double _dayTotal(List<Doc> docs, int daysAgo) =>
      _onDay(docs, daysAgo).fold(0.0, (a, d) => a + asDouble(d.data()!['total']));

  static String _versusYesterday(double today, double yesterday) {
    if (yesterday <= 0) return today > 0 ? 'first sales since yesterday' : 'no sales yet';
    final change = ((today - yesterday) / yesterday * 100).round();
    return '${change >= 0 ? '▲' : '▼'} ${change.abs()}% vs yesterday';
  }

  Widget _attention() {
    return StreamBuilder<List<InvoiceRequest>>(
      stream: _requests,
      builder: (context, bills) => StreamBuilder<List<Shift>>(
        stream: _shifts,
        builder: (context, shifts) => StreamBuilder<List<Product>>(
          stream: _products,
          builder: (context, products) {
            if (!bills.hasData && !shifts.hasData && !products.hasData) {
              return const Skeleton(rows: 3, height: 52);
            }
            final pendingBills =
                bills.data?.where((e) => e.status == 'pending').length ?? 0;
            final pendingShifts = s.isAdmin
                ? shifts.data?.where((e) => e.status == 'pending').length ?? 0
                : 0;
            final low = [...?products.data?.where((p) => p.isLowStock)]
              ..sort((a, b) => (a.stock ?? 0).compareTo(b.stock ?? 0));
            final rows = <Widget>[
              if (pendingBills > 0)
                _AttentionRow(
                  color: Section.bills.color,
                  icon: Icons.fact_check_rounded,
                  title: s.isAdmin
                      ? '$pendingBills bill${pendingBills == 1 ? '' : 's'} waiting for approval'
                      : '$pendingBills of your bills waiting for approval',
                  onTap: () => _go(Section.bills),
                ),
              if (pendingShifts > 0)
                _AttentionRow(
                  color: Section.attendance.color,
                  icon: Icons.schedule_rounded,
                  title: '$pendingShifts shift${pendingShifts == 1 ? '' : 's'} to approve',
                  onTap: () => _go(Section.attendance),
                ),
              for (final p in low.take(5))
                _AttentionRow(
                  color: Brand.red,
                  icon: Icons.inventory_2_rounded,
                  title: p.name,
                  subtitle: p.packSize.isEmpty ? 'Running low' : '${p.packSize} · running low',
                  trailing: '${p.stock} left',
                  onTap: () => _go(Section.products),
                ),
            ];
            if (rows.isEmpty) {
              return const _Calm(text: 'All caught up. Nothing is waiting on you.');
            }
            return Column(children: rows);
          },
        ),
      ),
    );
  }

  Widget _recentOrders() => StreamBuilder<List<Doc>>(
        stream: _orders,
        builder: (context, snap) {
          if (snap.hasError) return ListTile(title: Text(errorText(snap.error!)));
          final docs = snap.data;
          if (docs == null) return const Skeleton(rows: 4, height: 52);
          if (docs.isEmpty) return const _Calm(text: 'No online orders yet.');
          final theme = Theme.of(context);
          return Column(children: [
            for (final d in docs.take(5))
              ListTile(
                onTap: () => _go(Section.orders),
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: tint(context, Section.orders.color),
                  child: Text(
                    customerName(d.data()!).characters.firstOrNull?.toUpperCase() ?? '?',
                    style: TextStyle(
                        color: Section.orders.color, fontWeight: FontWeight.w800),
                  ),
                ),
                title: Text(customerName(d.data()!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${money(asDouble(d.data()!['total']))} · ${dateTime(bookingDate(d.data()!['booking']))}',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 12.5),
                ),
                trailing: StatusChip(
                    '${d.data()!['status'] ?? ''}'.replaceFirst('Order ', '')),
              ),
          ]);
        },
      );
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.session,
    required this.wide,
    required this.onBill,
    required this.onSecondary,
  });
  final Session session;
  final bool wide;
  final VoidCallback onBill;
  final VoidCallback onSecondary;

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final first = session.name.split(' ').first;
    final text = Theme.of(context).textTheme;
    final buttons = Wrap(spacing: 10, runSpacing: 10, children: [
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Brand.primary,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        onPressed: onBill,
        icon: const Icon(Icons.point_of_sale_rounded),
        label: const Text('Make bill'),
      ),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          side: const BorderSide(color: Colors.white54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
        onPressed: onSecondary,
        icon: Icon(session.isAdmin ? Icons.local_shipping_outlined : Icons.schedule_rounded),
        label: Text(session.isAdmin ? 'Online orders' : 'My shifts'),
      ),
    ]);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A84E0), Color(0xFF0059A8), Color(0xFF1B2559)],
        ),
      ),
      child: Stack(children: [
        // Soft circles for depth.
        Positioned(
          right: -60,
          top: -80,
          child: _Circle(size: 260, color: Colors.white.withValues(alpha: .07)),
        ),
        Positioned(
          left: -40,
          bottom: -90,
          child: _Circle(size: 200, color: Colors.white.withValues(alpha: .05)),
        ),
        Padding(
          padding: EdgeInsets.all(wide ? 28 : 20),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(day(DateTime.now()),
                      style: const TextStyle(
                          color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 12),
                Text('$_greeting, $first',
                    style: (wide ? text.headlineMedium : text.headlineSmall)?.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w800, height: 1.15)),
                const SizedBox(height: 6),
                Text(
                  session.isManager
                      ? "Here's how the store is doing today."
                      : 'Scan items to start a bill for a customer.',
                  style: const TextStyle(color: Colors.white70, fontSize: 15),
                ),
                const SizedBox(height: 20),
                buttons,
              ]),
            ),
            if (wide) ...[
              const SizedBox(width: 24),
              SvgPicture.asset(
                Section.home.art,
                width: 190,
                height: 190,
                excludeFromSemantics: true,
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
      width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

class _Kpi<T> extends StatelessWidget {
  const _Kpi({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.stream,
    required this.value,
    required this.onTap,
    this.note,
  });
  final String label;
  final IconData icon;
  final Color color;
  final Stream<T>? stream;
  final String Function(T) value;
  final String Function(T)? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: StreamBuilder<T>(
            stream: stream,
            builder: (context, snap) {
              final data = snap.data;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                          color: tint(context, color), borderRadius: BorderRadius.circular(10)),
                      child: Icon(icon, color: color, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant)),
                    ),
                  ]),
                  const Spacer(),
                  if (data != null)
                    Text(value(data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()]))
                  else if (snap.hasError)
                    const Text('—', style: TextStyle(fontSize: 22))
                  else
                    const SizedBox(
                        width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  if (data != null && note != null)
                    Text(note!(data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A titled card on the home page. [bare] skips the inner card for children
/// that draw their own.
class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child, this.action, this.bare = false});
  final String title;
  final Widget child;
  final Widget? action;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
      child: Row(children: [
        Expanded(
          child: Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
        ),
        if (action != null) SizedBox(height: 32, child: action),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      header,
      if (bare)
        child
      else
        Card(
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: child),
        ),
    ]);
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({
    required this.color,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });
  final Color color;
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        leading: Container(
          width: 36,
          height: 36,
          decoration:
              BoxDecoration(color: tint(context, color), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 19),
        ),
        title: Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(fontSize: 12.5)),
        trailing: trailing == null
            ? const Icon(Icons.chevron_right_rounded)
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: tint(context, color), borderRadius: BorderRadius.circular(20)),
                child: Text(trailing!,
                    style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800)),
              ),
      );
}

class _Calm extends StatelessWidget {
  const _Calm({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(18),
        child: Row(children: [
          const Icon(Icons.check_circle_rounded, color: Brand.green),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ]),
      );
}

/// Seven days of takings as bars: shop bills, plus online orders for those
/// who can see them.
class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.shop, required this.online});
  final Stream<List<Doc>> shop;
  final Stream<List<Doc>>? online;

  static List<double> _byDay(List<Doc> docs) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - 6);
    final totals = List<double>.filled(7, 0);
    for (final d in docs) {
      final when = bookingDate(d.data()!['booking']);
      if (when == null || when.isBefore(start)) continue;
      final i = DateTime(when.year, when.month, when.day).difference(start).inDays;
      if (i >= 0 && i < 7) totals[i] += asDouble(d.data()!['total']);
    }
    return totals;
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Doc>>(
        stream: shop,
        builder: (context, s) => StreamBuilder<List<Doc>>(
          stream: online,
          builder: (context, o) {
            if (s.hasError) {
              return ListTile(title: Text(errorText(s.error!)));
            }
            if (!s.hasData) return const Skeleton(rows: 3, height: 70);
            return _bars(context, _byDay(s.data!), o.hasData ? _byDay(o.data!) : null);
          },
        ),
      );

  Widget _bars(BuildContext context, List<double> shop, List<double>? online) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final totals = [for (var i = 0; i < 7; i++) shop[i] + (online?[i] ?? 0)];
    final top = totals.fold(0.0, (a, b) => b > a ? b : a);
    final week = totals.fold(0.0, (a, b) => a + b);
    final now = DateTime.now();
    const shopColor = Brand.primary;
    final onlineColor = Section.orders.color;

    Widget legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12, color: muted)),
        ]);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(money(week),
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('this week', style: TextStyle(color: muted)),
          ),
          const Spacer(),
          Wrap(spacing: 12, children: [
            legend(shopColor, 'Shop'),
            if (online != null) legend(onlineColor, 'Online'),
          ]),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 190,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Tooltip(
                  message: [
                    'Shop ${money(shop[i])}',
                    if (online != null) 'Online ${money(online[i])}',
                  ].join('\n'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text(
                        totals[i] == 0 ? '' : _short(totals[i]),
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700, color: muted),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: top == 0 ? 0.02 : (totals[i] / top).clamp(0.02, 1.0),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Column(children: [
                                if (online != null && online[i] > 0)
                                  Expanded(
                                    flex: (online[i] * 100).round(),
                                    child: Container(color: onlineColor),
                                  ),
                                Expanded(
                                  flex: shop[i] > 0 || online == null || online[i] == 0
                                      ? (shop[i] * 100).round().clamp(1, 1 << 30)
                                      : 1,
                                  child: Container(
                                    color: shop[i] > 0
                                        ? (i == 6 ? shopColor : shopColor.withValues(alpha: .55))
                                        : theme.colorScheme.outlineVariant,
                                  ),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        i == 6
                            ? 'Today'
                            : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][
                                DateTime(now.year, now.month, now.day - 6 + i).weekday - 1],
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: i == 6 ? FontWeight.w800 : FontWeight.w500,
                            color: i == 6 ? theme.colorScheme.onSurface : muted),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  static String _short(double v) =>
      v >= 100000 ? '₹${(v / 100000).toStringAsFixed(1)}L' : v >= 1000 ? '₹${(v / 1000).toStringAsFixed(1)}k' : '₹${v.round()}';
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                fontSize: 12,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

class _ToolGrid extends StatelessWidget {
  const _ToolGrid({required this.sections, required this.wide, required this.onOpen});
  final List<Section> sections;
  final bool wide;
  final ValueChanged<Section> onOpen;

  @override
  Widget build(BuildContext context) => GridView(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: wide ? 240 : 200,
          mainAxisExtent: wide ? 178 : 168,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final s in sections) _ToolTile(section: s, onOpen: onOpen)],
      );
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.section, required this.onOpen});
  final Section section;
  final ValueChanged<Section> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(section),
        hoverColor: tint(context, section.color, .05, .1),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionArt(section, size: 72),
              const Spacer(),
              Icon(Icons.arrow_outward_rounded, size: 18, color: section.color),
            ]),
            const Spacer(),
            Text(section.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text(section.look.blurb,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12.5, height: 1.25, color: theme.colorScheme.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}

/// One subscription to [source] for any number of listeners; a late listener
/// gets the latest value straight away.
class _Replay<T> {
  _Replay(this._source);
  final Stream<T> _source;
  final _listeners = <MultiStreamController<T>>{};
  StreamSubscription<T>? _subscription;
  T? _last;
  bool _has = false;

  late final Stream<T> stream = Stream<T>.multi((listener) {
    _listeners.add(listener);
    if (_has) listener.add(_last as T);
    _subscription ??= _source.listen(
      (v) {
        _last = v;
        _has = true;
        for (final l in _listeners.toList()) {
          l.add(v);
        }
      },
      onError: (Object e, StackTrace st) {
        for (final l in _listeners.toList()) {
          l.addError(e, st);
        }
      },
    );
    listener.onCancel = () => _listeners.remove(listener);
  }, isBroadcast: true);

  void close() => _subscription?.cancel();
}
