import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/billing_repo.dart';
import '../data/club_card.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import 'billing.dart';

/// The invoice for a counter sale, including the club card and its points.
class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({
    super.key,
    required this.saleId,
    required this.lines,
    required this.tier,
    required this.phone,
    required this.cardId,
    required this.points,
    this.date,
  });

  ReceiptScreen.fromSale(Doc sale, {super.key})
    : saleId = sale.id,
      lines = [
        for (final m in (sale.map['lines'] as List? ?? const []))
          BillLine(
            productId: asString((m as Map)['productId']),
            name: asString(m['name']),
            mrp: asNum(m['mrp']),
            selling: asNum(m['price']),
            count: asNum(m['count']).toInt(),
          ),
      ],
      tier = '',
      phone = sale.str('phone'),
      cardId = sale.str('cardId'),
      points = sale.number('points').toInt(),
      date = switch (sale.map['createdAt']) {
        final Timestamp t => t.toDate(),
        _ => null,
      };

  final String saleId, tier, phone, cardId;
  final List<BillLine> lines;
  final int points;
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final total = billTotal(lines, tier);
    final mrp = lines.fold<num>(0, (s, l) => s + l.mrp * l.count);
    Widget row(String a, String b, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(a)),
          Text(
            b,
            style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null,
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Invoice')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Invoice $saleId',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                DateFormat('d MMM yyyy, h:mm a').format(date ?? DateTime.now()),
              ),
              if (phone.isNotEmpty) Text('Customer: $phone'),
              if (cardId.isNotEmpty) Text('Club card: $cardId'),
              if (tier.isNotEmpty) Text('Category: ${tierLabels[tier]}'),
              const Divider(height: 32),
              for (final l in lines)
                row(
                  '${l.name} × ${l.count}',
                  money(l.priceFor(tier) * l.count),
                ),
              const Divider(height: 32),
              row('MRP total', money(mrp)),
              row('You saved', money(mrp - total)),
              row('Total paid', money(total), bold: true),
              if (cardId.isNotEmpty)
                row('Club points earned', '$points', bold: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// Recent counter sales.
class SalesScreen extends StatelessWidget {
  const SalesScreen({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader('Counter sales'),
        Expanded(
          child: StreamView<List<Doc>>(
            stream: BillingRepo.sales(),
            builder: (context, docs) => docs.isEmpty
                ? const Center(child: Text('No counter sales yet'))
                : ListView(
                    children: [
                      for (final d in docs)
                        Card(
                          child: ListTile(
                            title: Text(money(d.number('total'))),
                            subtitle: Text(
                              [
                                d.id,
                                if (d.str('cardId').isNotEmpty)
                                  '${d.str('cardId')} · ${d.number('points')} pts',
                              ].join('  ·  '),
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => ReceiptScreen.fromSale(d),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    ),
  );
}
