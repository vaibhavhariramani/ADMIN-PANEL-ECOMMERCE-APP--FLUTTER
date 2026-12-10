import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../widgets/common.dart';

/// Overview counts for the store.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onOpen});

  /// Opens another section by its index in the sidebar.
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PageHeader('Dashboard'),
        StreamView<List<Doc>>(
          stream: dataProvider.orders(),
          builder: (context, orders) {
            int count(String s) =>
                orders.where((o) => o.str('status') == s).length;
            final revenue = orders
                .where((o) => o.str('status') == OrderStatus.completed)
                .fold<num>(0, (sum, o) => sum + o.number('total'));
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _Stat(
                  'New orders',
                  '${count(OrderStatus.placed)}',
                  Icons.fiber_new_outlined,
                  Colors.blue,
                  () => onOpen(7),
                ),
                _Stat(
                  'Accepted / picked up',
                  '${count(OrderStatus.accepted) + count(OrderStatus.pickedUp)}',
                  Icons.local_shipping_outlined,
                  Colors.deepPurple,
                  () => onOpen(7),
                ),
                _Stat(
                  'Completed',
                  '${count(OrderStatus.completed)}',
                  Icons.check_circle_outline,
                  Colors.green,
                  () => onOpen(8),
                ),
                _Stat(
                  'Completed revenue',
                  '₹$revenue',
                  Icons.payments_outlined,
                  Colors.teal,
                  () => onOpen(8),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _CountStat(
              'Products',
              dataProvider.products(),
              Icons.inventory_2_outlined,
              () => onOpen(6),
            ),
            _CountStat(
              'Customers',
              dataProvider.users(),
              Icons.people_outline,
              () => onOpen(3),
            ),
            _CountStat(
              'Delivery partners',
              dataProvider.employees(),
              Icons.delivery_dining,
              () => onOpen(11),
            ),
            _CountStat(
              'Service regions',
              dataProvider.regions(),
              Icons.location_on_outlined,
              () => onOpen(1),
            ),
          ],
        ),
      ],
    );
  }
}

class _CountStat extends StatelessWidget {
  const _CountStat(this.label, this.stream, this.icon, this.onTap);
  final String label;
  final Stream<List<Doc>> stream;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Doc>>(
      stream: stream,
      builder: (context, s) => _Stat(
        label,
        s.hasData ? '${s.data!.length}' : '…',
        icon,
        Colors.blueGrey,
        onTap,
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon, this.color, this.onTap);
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(label, style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
