import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../widgets/common.dart';
import 'product_form.dart';

/// Edit an existing product.
class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});
  final String productId;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  final _form = GlobalKey<FormState>();
  ProductDraft? _draft;

  @override
  void initState() {
    super.initState();
    dataProvider.col(Collections.products).doc(widget.productId).get().then((
      d,
    ) {
      if (mounted) setState(() => _draft = ProductDraft.fromDoc(d));
    });
  }

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final draft = _draft!;
    if (!_form.currentState!.validate()) return;
    final ok = await runWithProgress(context, () async {
      await dataProvider
          .col(Collections.products)
          .doc(widget.productId)
          .update(await draft.toFields());
    }, success: 'Product updated');
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    void refresh() => setState(() {});
    return Scaffold(
      appBar: AppBar(
        title: Text(draft?.name.text ?? 'Product'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: draft == null ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save changes'),
            ),
          ),
        ],
      ),
      body: draft == null
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          ProductDetailsFields(
                            draft: draft,
                            onChanged: refresh,
                          ),
                          ProductPriceFields(draft: draft),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          ProductFilterFields(draft: draft, onChanged: refresh),
                          ProductRegionFields(draft: draft, onChanged: refresh),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
