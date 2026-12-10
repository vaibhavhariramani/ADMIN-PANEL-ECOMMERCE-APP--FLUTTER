import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import 'product_details.dart';

/// Product catalogue with search and category filter.
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _search = '';
  String? _category;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeader(
          'Products',
          actions: [
            SearchBox(
              hint: 'Search products',
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(width: 12),
            StreamView<List<Doc>>(
              stream: dataProvider.categories(),
              builder: (context, docs) => DropdownButton<String?>(
                value: _category,
                hint: const Text('All categories'),
                onChanged: (v) => setState(() => _category = v),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All categories'),
                  ),
                  for (final d in docs)
                    DropdownMenuItem(
                      value: d.str('name'),
                      child: Text(d.str('name')),
                    ),
                ],
              ),
            ),
          ],
        ),
        StreamView<List<Doc>>(
          stream: dataProvider.products(category: _category),
          builder: (context, docs) {
            final q = _search.toLowerCase();
            final rows = docs
                .where(
                  (d) => q.isEmpty || d.str('name').toLowerCase().contains(q),
                )
                .toList();
            if (rows.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('No products found.')),
                ),
              );
            }
            return GridView.extent(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              maxCrossAxisExtent: 360,
              mainAxisExtent: 150,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [for (final d in rows) _ProductCard(d)],
            );
          },
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard(this.doc);
  final Doc doc;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ProductDetailsScreen(productId: doc.id),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 120,
              height: 150,
              child: NetImage(doc.str('image')),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.str('name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(doc.str('quantity'), style: theme.textTheme.bodySmall),
                    const Spacer(),
                    Row(
                      children: [
                        Text(
                          '₹${doc.str('selling')}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '₹${doc.str('mrp')}',
                          style: const TextStyle(
                            color: Colors.grey,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Delete product',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(context),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    if (!await confirm(context, 'Delete ${doc.str('name')}?')) return;
    if (!context.mounted) return;
    await runWithProgress(
      context,
      () => doc.reference.delete(),
      success: 'Product deleted',
    );
  }
}
