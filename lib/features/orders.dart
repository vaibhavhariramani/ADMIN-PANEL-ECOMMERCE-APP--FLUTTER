import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  String _query = '';
  String? _status;

  bool _matches(Doc d) {
    final m = d.data()!;
    if (_status != null && m['status'] != _status) return false;
    if (_query.isEmpty) return true;
    return ['name', 'customerName', 'phone', 'pincode', 'address']
        .any((k) => '${m[k] ?? ''}'.toLowerCase().contains(_query));
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SearchField(
            hint: 'Search name, phone or pincode',
            onChanged: (q) => setState(() => _query = q)),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final s in <String?>[null, ...OrderRepo.statuses])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(s?.replaceFirst('Order ', '') ?? 'All'),
                    selected: _status == s,
                    onSelected: (_) => setState(() => _status = s),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Live<List<Doc>>(
            stream: OrderRepo.watch,
            builder: (context, docs) => CardList<Doc>(
              items: docs.where(_matches).toList(),
              empty: const EmptyState(
                  icon: Icons.local_shipping_outlined, title: 'No orders here'),
              itemBuilder: (context, d) => OrderCard(id: d.id, order: d.data()!),
            ),
          ),
        ),
      ]);
}

String customerName(Map<String, dynamic> m) {
  for (final k in ['customerName', 'name']) {
    final v = '${m[k] ?? ''}';
    if (v.isNotEmpty) return v;
  }
  return 'Customer';
}

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.id, required this.order});
  final String id;
  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          title: Text('${customerName(order)} · ${money(asDouble(order['total']))}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(dateTime(bookingDate(order['booking']))),
          trailing: StatusChip('${order['status'] ?? ''}'.replaceFirst('Order ', '')),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => _OrderDetail(id: id, initial: order))),
        ),
      );
}

class _OrderDetail extends StatefulWidget {
  const _OrderDetail({required this.id, required this.initial});
  final String id;
  final Map<String, dynamic> initial;

  @override
  State<_OrderDetail> createState() => _OrderDetailState();
}

class _OrderDetailState extends State<_OrderDetail> {
  late String _status = '${widget.initial['status'] ?? ''}';

  @override
  Widget build(BuildContext context) {
    final m = widget.initial;
    final step = OrderRepo.statuses.indexOf(_status);
    final next = step >= 0 && step < OrderRepo.statuses.length - 1
        ? OrderRepo.statuses[step + 1]
        : null;
    Widget row(String label, Object? value) => value == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: Text(label)),
              Text(money(asDouble(value))),
            ]),
          );
    return Scaffold(
      appBar: AppBar(title: const Text('Order')),
      body: PageBody(
        maxWidth: 760,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                      child: Text(customerName(m),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 18))),
                  StatusChip(_status.replaceFirst('Order ', '')),
                ]),
                SelectableText('${m['phone'] ?? ''}'),
                SelectableText('${m['address'] ?? ''}'),
                Text(dateTime(bookingDate(m['booking']))),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: step < 0 ? 0 : (step + 1) / OrderRepo.statuses.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(6),
                ),
              ]),
            ),
          ),
          const SectionTitle('Items'),
          Live<List<Doc>>(
            stream: () => OrderRepo.items(widget.id),
            skeleton: const Skeleton(rows: 3),
            builder: (context, items) => Column(children: [
              for (final d in items)
                ListTile(
                  leading: NetThumb('${d.data()!['image'] ?? ''}', size: 44),
                  title: Text('${d.data()!['name'] ?? ''}'),
                  subtitle: Text(
                      '${money(asDouble(d.data()!['price']))} × ${d.data()!['pieces'] ?? 1}'),
                  trailing: Text(money(asDouble(d.data()!['total']))),
                ),
            ]),
          ),
          const Divider(height: 24),
          row('Subtotal', m['sub']),
          row('Delivery', m['delivery']),
          row('You saved', m['saving']),
          row('Total', m['total']),
          const SizedBox(height: 20),
          if (next != null)
            BusyButton(
              key: ValueKey(next),
              label: 'Mark as ${next.replaceFirst('Order ', '')}',
              expand: true,
              onPressed: () async {
                await OrderRepo.setStatus(widget.id, next);
                if (mounted) setState(() => _status = next);
              },
            ),
        ]),
      ),
    );
  }
}
