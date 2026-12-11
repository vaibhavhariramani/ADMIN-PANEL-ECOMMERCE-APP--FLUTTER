import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'product_picker.dart';

class OffersPage extends StatelessWidget {
  const OffersPage({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Live<List<Doc>>(
          stream: OfferRepo.watch,
          builder: (context, docs) => CardList<Doc>(
            items: docs,
            empty: const EmptyState(
              icon: Icons.local_offer_outlined,
              title: 'No offers yet',
              message: 'An offer lowers selling prices in the shop app until you end it.',
            ),
            itemBuilder: (context, d) {
              final m = d.data()!;
              final active = m['active'] == true;
              final count = (m['previous'] as Map? ?? {}).length;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text('${m['title']}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 16)),
                      ),
                      StatusChip(active ? 'active' : 'ended'),
                    ]),
                    const SizedBox(height: 4),
                    Text('${m['percent']}% off MRP · $count product${count == 1 ? '' : 's'}'
                        ' · ${day((m['createdAt'] as dynamic)?.toDate() as DateTime?)}'),
                    if (active) ...[
                      const SizedBox(height: 12),
                      BusyButton(
                        label: 'End offer',
                        outlined: true,
                        onPressed: () async {
                          if (await confirm(context,
                              title: 'End this offer?',
                              message: 'Prices go back to what they were before.',
                              action: 'End offer')) {
                            await OfferRepo.end(d.id);
                          }
                        },
                      ),
                    ],
                  ]),
                ),
              );
            },
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => _OfferEditor(session: session))),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Make offer'),
        ),
      );
}

class _OfferEditor extends StatefulWidget {
  const _OfferEditor({required this.session});
  final Session session;

  @override
  State<_OfferEditor> createState() => _OfferEditorState();
}

class _OfferEditorState extends State<_OfferEditor> {
  final _title = TextEditingController();
  double _percent = 10;
  List<Product> _products = [];

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_title.text.trim().isEmpty) throw Exception('Name the offer.');
    if (_products.isEmpty) throw Exception('Choose at least one product.');
    if (_products.length > 200) throw Exception('Choose 200 products or fewer.');
    await OfferRepo.create(widget.session,
        title: _title.text.trim(),
        percent: _percent.round(),
        productIds: [for (final p in _products) p.id]);
    if (!mounted) return;
    toast(context, 'Offer is live');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Make offer')),
        body: PageBody(
          maxWidth: 640,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                  labelText: 'Offer name', hintText: 'Weekend sale'),
            ),
            const SizedBox(height: 16),
            Text('Discount: ${_percent.round()}% off MRP',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Slider(
              value: _percent,
              min: 5,
              max: 70,
              divisions: 13,
              label: '${_percent.round()}%',
              onChanged: (v) => setState(() => _percent = v),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await pickProducts(context, multiple: true);
                if (picked != null) setState(() => _products = picked);
              },
              icon: const Icon(Icons.checklist_rounded),
              label: Text(_products.isEmpty
                  ? 'Choose products'
                  : '${_products.length} selected (change)'),
            ),
            const SizedBox(height: 8),
            for (final p in _products)
              ListTile(
                leading: NetThumb(p.image, size: 40),
                title: Text(p.name),
                subtitle: Text('${money(p.selling)} now'),
              ),
            const SizedBox(height: 16),
            BusyButton(label: 'Start offer', onPressed: _create, expand: true),
          ]),
        ),
      );
}
