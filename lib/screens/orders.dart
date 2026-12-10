import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import 'order_details.dart';

enum OrdersView { active, completed, cancelled }

/// Formats the `booking` field (microseconds since epoch) as a date.
String formatBooking(Doc d, [String pattern = 'd MMM y, h:mm a']) {
  final micros = d.number('booking').toInt();
  if (micros <= 0) return '';
  return DateFormat(
    pattern,
  ).format(DateTime.fromMicrosecondsSinceEpoch(micros));
}

/// Order lists: in progress, completed or cancelled.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.view});
  final OrdersView view;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _search = '';
  String? _pincode;

  bool _inView(Doc d) {
    final status = d.str('status');
    switch (widget.view) {
      case OrdersView.completed:
        return status == OrderStatus.completed;
      case OrdersView.cancelled:
        return status == OrderStatus.cancelled;
      case OrdersView.active:
        return status != OrderStatus.completed &&
            status != OrderStatus.cancelled;
    }
  }

  String get _title => switch (widget.view) {
    OrdersView.active => 'Orders in progress',
    OrdersView.completed => 'Completed orders',
    OrdersView.cancelled => 'Cancelled orders',
  };

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeader(_title),
        StreamView<List<Doc>>(
          stream: dataProvider.orders(),
          builder: (context, docs) {
            final orders = docs.where(_inView).toList();
            final pincodes = {
              for (final o in orders)
                if (o.str('pincode').isNotEmpty) o.str('pincode'),
            }.toList()..sort();
            final q = _search.toLowerCase();
            final rows = orders
                .where(
                  (o) =>
                      (q.isEmpty ||
                          o.str('name').toLowerCase().contains(q) ||
                          o.str('phone').contains(q) ||
                          o.str('booking').contains(q)) &&
                      (_pincode == null || o.str('pincode') == _pincode),
                )
                .toList();
            return PaginatedDataTable(
              header: Text('${rows.length} orders'),
              showCheckboxColumn: false,
              rowsPerPage: rowsPerPage(rows.length),
              actions: [
                SearchBox(
                  hint: 'Name, phone or order ID',
                  onChanged: (v) => setState(() => _search = v),
                ),
                DropdownButton<String?>(
                  value: pincodes.contains(_pincode) ? _pincode : null,
                  hint: const Text('All pincodes'),
                  onChanged: (v) => setState(() => _pincode = v),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All pincodes'),
                    ),
                    for (final p in pincodes)
                      DropdownMenuItem(value: p, child: Text(p)),
                  ],
                ),
              ],
              columns: const [
                DataColumn(label: Text('Order ID')),
                DataColumn(label: Text('Placed')),
                DataColumn(label: Text('Customer')),
                DataColumn(label: Text('Phone')),
                DataColumn(label: Text('Total'), numeric: true),
                DataColumn(label: Text('Pincode')),
                DataColumn(label: Text('Status')),
              ],
              source: ListTableSource<Doc>(
                rows,
                (o) => [
                  DataCell(Text(o.str('booking'))),
                  DataCell(Text(formatBooking(o))),
                  DataCell(Text(o.str('name'))),
                  DataCell(Text(o.str('phone'))),
                  DataCell(Text('₹${o.str('total')}')),
                  DataCell(Text(o.str('pincode'))),
                  DataCell(StatusChip(o.str('status'))),
                ],
                onTap: (o) => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OrderDetailsScreen(orderId: o.id),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
