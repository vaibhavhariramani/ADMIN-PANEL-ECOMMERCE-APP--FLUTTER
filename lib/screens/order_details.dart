import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import 'orders.dart';

/// One order: items, price breakdown, status, customer and delivery partner.
class OrderDetailsScreen extends StatelessWidget {
  const OrderDetailsScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context) {
    return StreamView<Doc>(
      stream: dataProvider.order(orderId),
      builder: (context, order) => Scaffold(
        appBar: AppBar(title: Text('Order ${order.str('booking')}')),
        body: !order.exists
            ? const Center(child: Text('This order no longer exists.'))
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          children: [_ItemsCard(order), _PriceCard(order)],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 3,
                        child: Column(
                          children: [
                            _StatusCard(order),
                            _CustomerCard(order),
                            _DeliveryCard(order),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard(this.order);
  final Doc order;

  @override
  Widget build(BuildContext context) {
    return _Section('Items', [
      StreamView<List<Doc>>(
        stream: dataProvider.orderItems(order.id),
        builder: (context, items) {
          if (items.isEmpty) {
            return const ListTile(title: Text('No items recorded.'));
          }
          return Column(
            children: [
              for (final i in items)
                ListTile(
                  leading: SizedBox(
                    width: 56,
                    height: 56,
                    child: NetImage(i.str('image')),
                  ),
                  title: Text(i.str('name')),
                  subtitle: Text(i.str('quantity')),
                  trailing: Text(
                    '₹${i.str('price')} × ${i.str('pieces')} = ₹${i.str('total')}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          );
        },
      ),
    ]);
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard(this.order);
  final Doc order;

  @override
  Widget build(BuildContext context) {
    final sub = order.number('sub');
    final delivery = order.number('delivery');
    final saving = order.number('saving');
    final discount = sub > 0 ? (saving / sub * 100).floor() : 0;
    Widget line(String k, String v, {Color? color}) => ListTile(
      dense: true,
      title: Text(k),
      trailing: Text(
        v,
        style: TextStyle(fontWeight: FontWeight.w600, color: color),
      ),
    );
    return _Section('Price details', [
      line('Items total', '₹$sub'),
      line('Delivery charge', '₹$delivery'),
      line('Discount', '$discount% off', color: Colors.green),
      line('You saved', '- ₹$saving', color: Colors.green),
      const Divider(),
      ListTile(
        title: const Text(
          'Order total',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        subtitle: const Text('Including all taxes'),
        trailing: Text(
          '₹${order.str('total')}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
    ]);
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard(this.order);
  final Doc order;

  @override
  Widget build(BuildContext context) {
    final status = order.str('status');
    return _Section('Booking', [
      ListTile(
        title: Text(order.str('booking')),
        subtitle: Text(formatBooking(order)),
        trailing: StatusChip(status),
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: DropdownButtonFormField<String>(
          initialValue: OrderStatus.all.contains(status) ? status : null,
          decoration: const InputDecoration(
            labelText: 'Update status',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final s in OrderStatus.all)
              DropdownMenuItem(value: s, child: Text(s)),
          ],
          onChanged: (v) {
            if (v == null || v == status) return;
            runWithProgress(
              context,
              () => order.reference.update({'status': v}),
              success: 'Status changed to $v',
            );
          },
        ),
      ),
    ]);
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard(this.order);
  final Doc order;

  @override
  Widget build(BuildContext context) {
    return _Section('Customer', [
      ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(order.str('name')),
        subtitle: Text(order.str('phone')),
      ),
      ListTile(
        leading: const Icon(Icons.local_shipping_outlined),
        title: const Text('Shipping address'),
        subtitle: Text(order.str('address')),
      ),
    ]);
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard(this.order);
  final Doc order;

  @override
  Widget build(BuildContext context) {
    final assigned = order.str('deliveryBoy');
    return _Section('Delivery partner', [
      StreamView<List<Doc>>(
        stream: dataProvider.employees(),
        builder: (context, docs) {
          if (docs.isEmpty) {
            return const ListTile(
              title: Text('No delivery staff registered yet.'),
            );
          }
          return RadioGroup<String>(
            groupValue: assigned.isEmpty ? null : assigned,
            onChanged: (id) {
              final e = docs.firstWhere((d) => d.id == id);
              runWithProgress(
                context,
                () => order.reference.update({
                  'deliveryBoy': e.id,
                  'boyName': e.str('name'),
                  'boyPhone': e.str('phone'),
                  'status': OrderStatus.pickedUp,
                }),
                success: 'Assigned to ${e.str('name')}',
              );
            },
            child: Column(
              children: [
                for (final e in docs)
                  RadioListTile<String>(
                    value: e.id,
                    secondary: Avatar(e.str('image')),
                    title: Text(e.str('name')),
                    subtitle: Text(e.str('phone')),
                  ),
              ],
            ),
          );
        },
      ),
    ]);
  }
}
