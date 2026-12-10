import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../widgets/common.dart';
import 'product_form.dart';

/// Five-step wizard to add a product.
class NewProductScreen extends StatefulWidget {
  const NewProductScreen({super.key});

  @override
  State<NewProductScreen> createState() => _NewProductScreenState();
}

class _NewProductScreenState extends State<NewProductScreen> {
  var _draft = ProductDraft();
  final _detailsKey = GlobalKey<FormState>();
  final _priceKey = GlobalKey<FormState>();
  int _step = 0;
  bool _verified = false;
  String? _error;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  bool _validate() {
    String? error;
    switch (_step) {
      case 0:
        if (!_detailsKey.currentState!.validate()) return false;
        if (_draft.image == null) error = 'Add a product image.';
      case 1:
        if (_draft.categories.isEmpty) error = 'Pick at least one category.';
      case 2:
        if (!_priceKey.currentState!.validate()) return false;
      case 3:
        if (_draft.pincodes.isEmpty) error = 'Pick at least one pincode.';
      case 4:
        if (!_verified) error = 'Confirm that the details are correct.';
    }
    setState(() => _error = error);
    return error == null;
  }

  Future<void> _next() async {
    if (!_validate()) return;
    if (_step < 4) {
      setState(() => _step++);
      return;
    }
    final ok = await runWithProgress(context, () async {
      await dataProvider.col(Collections.products).add(await _draft.toFields());
    }, success: 'Product added');
    if (ok && mounted) {
      final old = _draft;
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      setState(() {
        _draft = ProductDraft();
        _step = 0;
        _verified = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    void refresh() => setState(() {});
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PageHeader('New product'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StepHeader(
                  current: _step,
                  onTap: (i) {
                    if (i < _step) setState(() => _step = i);
                  },
                ),
                const Divider(height: 32),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Visibility(
                      visible: _step == 0,
                      maintainState: true,
                      child: Form(
                        key: _detailsKey,
                        child: ProductDetailsFields(
                          draft: _draft,
                          onChanged: refresh,
                        ),
                      ),
                    ),
                    Visibility(
                      visible: _step == 1,
                      maintainState: true,
                      child: ProductFilterFields(
                        draft: _draft,
                        onChanged: refresh,
                      ),
                    ),
                    Visibility(
                      visible: _step == 2,
                      maintainState: true,
                      child: Form(
                        key: _priceKey,
                        child: ProductPriceFields(draft: _draft),
                      ),
                    ),
                    Visibility(
                      visible: _step == 3,
                      maintainState: true,
                      child: ProductRegionFields(
                        draft: _draft,
                        onChanged: refresh,
                      ),
                    ),
                    Visibility(
                      visible: _step == 4,
                      maintainState: true,
                      child: _summary(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_error != null)
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      )
                    else
                      const Spacer(),
                    if (_step > 0)
                      TextButton(
                        onPressed: () => setState(() {
                          _step--;
                          _error = null;
                        }),
                        child: const Text('Back'),
                      ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _next,
                      child: Text(_step == 4 ? 'Save product' : 'Next'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _summary() {
    final d = _draft;
    Widget line(String k, String v) => ListTile(
      dense: true,
      title: Text(k),
      trailing: Text(v.isEmpty ? '-' : v),
    );
    return Column(
      children: [
        line('Name', d.name.text),
        line('Pack size', d.quantity.text),
        line('M.R.P / selling', '${d.mrp.text} / ${d.selling.text}'),
        line('Categories', d.categories.join(', ')),
        line('Sub-categories', d.tags.join(', ')),
        line('Pincodes', d.pincodes.join(', ')),
        CheckboxListTile(
          value: _verified,
          onChanged: (v) => setState(() => _verified = v ?? false),
          title: const Text('All the details are correct'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
      ],
    );
  }
}

const _steps = ['Details', 'Category', 'Price', 'Regions', 'Verify'];

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.current, required this.onTap});
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Divider(
                thickness: 2,
                color: i <= current ? scheme.primary : Colors.black12,
              ),
            ),
          InkWell(
            onTap: () => onTap(i),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: i <= current
                        ? scheme.primary
                        : Colors.black26,
                    child: i < current
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _steps[i],
                    style: TextStyle(
                      fontWeight: i == current
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
