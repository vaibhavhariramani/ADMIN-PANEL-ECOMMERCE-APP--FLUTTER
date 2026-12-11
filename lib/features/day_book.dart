import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/day_book.dart';
import '../data/repo.dart';

class DayBookCard extends StatefulWidget {
  const DayBookCard({super.key, required this.date});
  final DateTime date;

  @override
  State<DayBookCard> createState() => _DayBookCardState();
}

class _DayBookCardState extends State<DayBookCard> {
  late Stream<SalesSide> _shop = AccountsRepo.shop(widget.date);
  late Stream<SalesSide> _online = AccountsRepo.online(widget.date);

  void _reload() => setState(() {
        _shop = AccountsRepo.shop(widget.date);
        _online = AccountsRepo.online(widget.date);
      });

  Widget _row(String label, String value,
      {String? note, bool strong = false, Color? color}) {
    final style = TextStyle(
        fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
        fontFeatures: const [FontFeature.tabularFigures()]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(children: [
        Expanded(
          child: Text.rich(TextSpan(text: label, style: style, children: [
            if (note != null)
              TextSpan(
                  text: '  $note',
                  style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ])),
        ),
        Text(value, style: style.copyWith(color: color, fontSize: strong ? 16 : 14)),
      ]),
    );
  }

  Widget _book(SalesSide shop, SalesSide online) {
    final sales = shop.sales + online.sales;
    final cost = shop.cost + online.cost;
    final uncosted = shop.uncosted + online.uncosted;
    final profit = sales - cost;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _row('Shop sales (offline)', money(shop.sales), note: '${shop.bills} bills'),
      const Divider(),
      _row('Online sales', money(online.sales), note: '${online.bills} orders'),
      const Divider(),
      _row('Total sales', money(sales), strong: true),
      const Divider(),
      _row('Purchasing cost of goods sold', money(cost)),
      const Divider(),
      _row('Gross profit', money(profit),
          strong: true, color: profit < 0 ? Brand.red : Brand.green),
      if (uncosted > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Text(
              '$uncosted item(s) sold have no purchase price, so profit looks higher than it is.',
              style: const TextStyle(fontSize: 12, color: Brand.amber)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => Card(
        child: StreamBuilder<SalesSide>(
          stream: _shop,
          builder: (context, shop) => StreamBuilder<SalesSide>(
            stream: _online,
            builder: (context, online) {
              final error = shop.error ?? online.error;
              if (error != null) {
                return ListTile(
                  title: const Text("Couldn't load the accounts"),
                  subtitle: Text(errorText(error)),
                  trailing: TextButton(onPressed: _reload, child: const Text('Retry')),
                );
              }
              if (!shop.hasData || !online.hasData) {
                return const Skeleton(rows: 4, height: 52);
              }
              return _book(shop.data!, online.data!);
            },
          ),
        ),
      );
}
