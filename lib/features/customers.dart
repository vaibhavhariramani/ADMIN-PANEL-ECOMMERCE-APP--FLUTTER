import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/widgets.dart';
import '../data/club_card.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'orders.dart';

/// A customer as seen through their online orders.
class Customer {
  Customer(this.key, this.orders);
  final String key;

  /// Newest first.
  final List<Doc> orders;

  Map<String, dynamic> get _latest => orders.first.data()!;
  String get name => customerName(_latest);
  String get phone => '${_latest['phone'] ?? ''}';
  String get address => '${_latest['address'] ?? ''}';
  String get uid => '${_latest['user'] ?? ''}';
  double get spent => orders.fold(0, (s, d) => s + asDouble(d.data()!['total']));
  bool matches(String q) =>
      q.isEmpty || name.toLowerCase().contains(q) || phone.contains(q);

  /// [orders] must already be newest first.
  static List<Customer> fromOrders(List<Doc> orders) {
    final groups = <String, List<Doc>>{};
    for (final d in orders) {
      final uid = '${d.data()!['user'] ?? ''}';
      final key = uid.isNotEmpty ? uid : phoneKey('${d.data()!['phone'] ?? ''}');
      if (key.isNotEmpty) groups.putIfAbsent(key, () => []).add(d);
    }
    return [for (final e in groups.entries) Customer(e.key, e.value)];
  }
}

Stream<List<Customer>> watchCustomers() =>
    OrderRepo.watch(limit: 1000).map(Customer.fromOrders);

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key});

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  String _query = '';

  void _open(Customer c) => Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => _CustomerDetail(c)));

  static const _empty =
      EmptyState(icon: Icons.people_alt_outlined, title: 'No customers found');

  Widget _tile(BuildContext context, Customer c) {
    final muted = TextStyle(
        fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(c),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(c.phone, maxLines: 1, style: muted),
            const Spacer(),
            Text(money(c.spent),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('${c.orders.length} orders', style: muted),
          ]),
        ),
      ),
    );
  }

  Widget _table(List<Customer> customers) {
    if (customers.isEmpty) return _empty;
    DataCell text(String value, double width) => DataCell(SizedBox(
        width: width,
        child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis)));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: DataTable(
                showCheckboxColumn: false,
                headingRowColor: WidgetStatePropertyAll(
                    Theme.of(context).colorScheme.surfaceContainerHighest),
                headingTextStyle: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
                columns: const [
                  DataColumn(label: Text('Customer')),
                  DataColumn(label: Text('Phone')),
                  DataColumn(label: Text('Address')),
                  DataColumn(label: Text('Orders'), numeric: true),
                  DataColumn(label: Text('Total spent'), numeric: true),
                  DataColumn(label: Text('Last order')),
                ],
                rows: [
                  for (final c in customers)
                    DataRow(onSelectChanged: (_) => _open(c), cells: [
                      text(c.name, 160),
                      DataCell(Text(c.phone)),
                      text(c.address, 240),
                      DataCell(Text('${c.orders.length}')),
                      DataCell(Text(money(c.spent))),
                      DataCell(Text(
                          dateTime(bookingDate(c.orders.first.data()!['booking'])))),
                    ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A table needs the room; narrow browser windows get the grid too.
    final table = kIsWeb && MediaQuery.sizeOf(context).width >= 700;
    return Column(children: [
      SearchField(
          hint: 'Search name or phone', onChanged: (q) => setState(() => _query = q)),
      Expanded(
        child: Live<List<Customer>>(
          stream: watchCustomers,
          builder: (context, all) {
            final found = all.where((c) => c.matches(_query)).toList();
            return table
                ? _table(found)
                : CardGrid<Customer>(
                    items: found, itemBuilder: _tile, empty: _empty, tileHeight: 128);
          },
        ),
      ),
    ]);
  }
}

class _CustomerDetail extends StatefulWidget {
  const _CustomerDetail(this.customer);
  final Customer customer;

  @override
  State<_CustomerDetail> createState() => _CustomerDetailState();
}

class _CustomerDetailState extends State<_CustomerDetail> {
  late Future<ClubCard?> _card = CustomerRepo.clubCardOf(widget.customer.uid);

  Future<void> _setTier(ClubCard card, String tier) async {
    try {
      await CustomerRepo.setCardTier(card.id, tier);
      if (!mounted) return;
      setState(() => _card = CustomerRepo.clubCardOf(widget.customer.uid));
      toast(context, 'Category saved. It applies the next time ${card.id} is scanned.');
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    return Scaffold(
      appBar: AppBar(title: Text(c.name)),
      body: PageBody(
        maxWidth: 760,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SelectableText(c.phone),
                if (c.address.isNotEmpty) SelectableText(c.address),
                const SizedBox(height: 8),
                Text('${c.orders.length} orders · ${money(c.spent)} spent',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                FutureBuilder<ClubCard?>(
                  future: _card,
                  builder: (context, s) {
                    if (s.connectionState == ConnectionState.waiting) {
                      return const LinearProgressIndicator();
                    }
                    final card = s.data;
                    if (card == null) return const Text('No club card yet');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Club card ${card.id} · ${card.available} points'),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          key: ValueKey('${card.id}${card.tier}'),
                          initialValue: card.tier,
                          isDense: true,
                          decoration: const InputDecoration(
                            labelText: 'Customer category',
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem(value: '', child: Text('Regular')),
                            for (final e in tierLabels.entries)
                              DropdownMenuItem(value: e.key, child: Text(e.value)),
                          ],
                          onChanged: (v) {
                            if (v != null && v != card.tier) _setTier(card, v);
                          },
                        ),
                      ],
                    );
                  },
                ),
              ]),
            ),
          ),
          const SectionTitle('Orders'),
          for (final d in c.orders)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OrderCard(id: d.id, order: d.data()!),
            ),
        ]),
      ),
    );
  }
}
