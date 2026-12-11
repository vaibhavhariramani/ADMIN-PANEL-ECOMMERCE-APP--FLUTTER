import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/format.dart';
import '../core/image_field.dart';
import '../core/scanner.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/barcode_lookup.dart';
import '../data/models.dart';
import '../data/repo.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key, required this.session});
  final Session session;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  String _query = '';
  bool _lowOnly = false;
  String _category = '';
  late final _categoryList = CategoryRepo.watch();

  Widget _chips() => SizedBox(
        height: 48,
        child: StreamBuilder<List<Doc>>(
          stream: _categoryList,
          builder: (context, snap) => ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              FilterChip(
                label: const Text('Low stock'),
                selected: _lowOnly,
                onSelected: (v) => setState(() => _lowOnly = v),
              ),
              for (final c in snap.data ?? const <Doc>[])
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(c.id),
                    selected: _category == c.id,
                    onSelected: (v) => setState(() => _category = v ? c.id : ''),
                  ),
                ),
            ],
          ),
        ),
      );

  void _edit(Product? p) => Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => ProductEditor(session: widget.session, product: p)));

  Future<void> _setStock(Product p) async {
    final text = await askText(context,
        title: p.name,
        label: 'Units in stock',
        initial: '${p.stock ?? ''}',
        keyboard: TextInputType.number);
    if (text == null) return;
    final value = int.tryParse(text);
    try {
      if (value == null || value < 0) throw Exception('Enter a whole number.');
      await ProductRepo.setStock(p.id, value);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  Widget _card(BuildContext context, Product p) {
    Future<void> step(int delta) async {
      try {
        await ProductRepo.addStock(p.id, delta);
      } catch (e) {
        if (context.mounted) toast(context, errorText(e), error: true);
      }
    }

    final scheme = Theme.of(context).colorScheme;
    Widget button(String tooltip, IconData icon, VoidCallback? onPressed) => IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        onPressed: onPressed,
        icon: Icon(icon, size: 22));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _edit(p),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: NetPhoto(p.image)),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, height: 1.25)),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                    text: money(p.selling),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                    children: [
                      if (p.mrp > p.selling)
                        TextSpan(
                            text: '  ${money(p.mrp)}',
                            style: TextStyle(
                                fontWeight: FontWeight.w400,
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                                decoration: TextDecoration.lineThrough)),
                    ]),
                maxLines: 1,
              ),
              Text(
                p.stock == null ? 'Stock not tracked' : '${p.stock} in stock',
                maxLines: 1,
                style: TextStyle(
                    fontSize: 12,
                    color: p.isLowStock ? Brand.red : scheme.onSurfaceVariant),
              ),
            ]),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            if (p.stock != null)
              button('Remove one', Icons.remove_circle_outline,
                  p.stock! > 0 ? () => step(-1) : null),
            button('Set stock', Icons.inventory_outlined, () => _setStock(p)),
            if (p.stock != null)
              button('Add one', Icons.add_circle_outline, () => step(1)),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          SearchField(
              hint: 'Search by name or barcode',
              onChanged: (q) => setState(() => _query = q)),
          PageBody(child: _chips()),
          Expanded(
            child: Live<List<Product>>(
              stream: ProductRepo.watch,
              builder: (context, all) => CardGrid<Product>(
                tileHeight: 270,
                items: all
                    .where((p) =>
                        p.matches(_query) &&
                        (!_lowOnly || p.isLowStock) &&
                        (_category.isEmpty || p.category == _category))
                    .toList(),
                empty: const EmptyState(
                    icon: Icons.inventory_2_outlined, title: 'No products found'),
                itemBuilder: _card,
              ),
            ),
          ),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => _edit(null),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add product'),
        ),
      );
}

class ProductEditor extends StatefulWidget {
  const ProductEditor(
      {super.key, required this.session, this.product, this.barcode});
  final Session session;
  final Product? product;

  /// A new barcode to add; its details are looked up and filled in. The route
  /// returns the saved [Product].
  final String? barcode;

  @override
  State<ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends State<ProductEditor> {
  final _form = GlobalKey<FormState>();
  late final Product? p = widget.product;
  late final _barcode = TextEditingController(text: p?.id ?? widget.barcode);
  late final _name = TextEditingController(text: p?.name);
  late final _description = TextEditingController(text: p?.description);
  late final _pack = TextEditingController(text: p?.packSize);
  late final _mrp = TextEditingController(text: _number(p?.mrp));
  late final _cost = TextEditingController(text: _number(p?.cost));
  late final _selling = TextEditingController(text: _number(p?.selling));
  late final _stock = TextEditingController(text: '${p?.stock ?? ''}');
  late final _tiers = {
    for (final tier in tierLabels.keys)
      tier: TextEditingController(text: _number(p?.tierPrice(tier)))
  };
  late String _image = p?.image ?? '';
  late String _category = p?.category ?? '';
  late final _categories = CategoryRepo.watch();

  static String _number(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? '${v.toInt()}' : '$v');

  bool _searching = false;
  String _found = '';

  @override
  void initState() {
    super.initState();
    if (widget.barcode != null) _fill(widget.barcode!);
  }

  /// The form is usable meanwhile; anything already typed is left alone.
  Future<void> _fill(String barcode) async {
    _searching = true;
    final hint = await lookupBarcode(barcode);
    if (!mounted) return;
    setState(() {
      _searching = false;
      if (hint == null) {
        _found = 'Nothing found online. Type the details.';
        return;
      }
      _found = 'Filled from an online barcode database. Check before saving.';
      for (final (field, value) in [
        (_name, hint.name),
        (_description, hint.description),
        (_pack, hint.packSize),
      ]) {
        if (field.text.isEmpty) field.text = value;
      }
      if (_image.isEmpty) _image = hint.image;
    });
  }

  /// Keeps our own copy of an online picture, so the shop app doesn't depend on
  /// someone else's server. Falls back to the original link.
  Future<String> _ownImage(String url) async {
    if (!url.contains('facts.org/')) {
      return url;
    }
    try {
      final response =
          await http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return url;
      final ref = FirebaseStorage.instance
          .ref('shops/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putData(
          response.bodyBytes, SettableMetadata(contentType: 'image/jpeg'));
      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint('Could not copy product image: $e');
      return url;
    }
  }

  @override
  void dispose() {
    for (final c in _tiers.values) {
      c.dispose();
    }
    for (final c in [_barcode, _name, _description, _pack, _mrp, _cost, _selling, _stock]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) {
      throw Exception('Check the highlighted fields.');
    }
    // Typing doesn't change a stock count the editor didn't touch, so sales
    // made while it was open aren't overwritten.
    final stock = _stock.text == '${p?.stock ?? ''}' ? null : int.tryParse(_stock.text);
    await ProductRepo.save(
      barcode: _barcode.text.trim(),
      existing: p,
      name: _name.text.trim(),
      description: _description.text.trim(),
      packSize: _pack.text.trim(),
      mrp: asDouble(_mrp.text),
      cost: asDouble(_cost.text),
      selling: asDouble(_selling.text.trim().isEmpty ? _mrp.text : _selling.text),
      image: await _ownImage(_image),
      category: _category,
      stock: stock,
      clearStock: p?.stock != null && _stock.text.trim().isEmpty,
    );
    for (final e in _tiers.entries) {
      final price = e.value.text.trim().isEmpty ? null : asDouble(e.value.text);
      if (price != p?.tierPrice(e.key)) {
        await ProductRepo.setPrice(_barcode.text.trim(), price, tier: e.key);
      }
    }
    final saved = await ProductRepo.find(_barcode.text.trim());
    if (!mounted) return;
    toast(context, p == null ? 'Product added' : 'Product saved');
    Navigator.pop(context, saved);
  }

  Widget _field(String label, TextEditingController c,
          {String? Function(String)? validator,
          TextInputType? keyboard,
          String? helper,
          int lines = 1,
          bool enabled = true,
          Widget? suffix}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          enabled: enabled,
          maxLines: lines,
          keyboardType: keyboard,
          decoration:
              InputDecoration(labelText: label, helperText: helper, suffixIcon: suffix),
          validator: validator == null ? null : (v) => validator((v ?? '').trim()),
        ),
      );

  static String? _optionalAmount(String v) => v.isEmpty ? null : _amount(v);
  static String? _required(String v) => v.isEmpty ? 'Required' : null;
  static String? _amount(String v) => (double.tryParse(v) ?? -1) >= 0 ? null : 'Enter a number';

  @override
  Widget build(BuildContext context) {
    const decimal = TextInputType.numberWithOptions(decimal: true);
    return Scaffold(
      appBar: AppBar(
        title: Text(p == null ? 'Add product' : 'Edit product'),
        actions: [
          if (p != null && widget.session.isAdmin)
            IconButton(
              tooltip: 'Delete product',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirm(context,
                    title: 'Delete ${p!.name}?',
                    message: 'It will disappear from the shop app.',
                    action: 'Delete',
                    destructive: true)) {
                  return;
                }
                try {
                  await ProductRepo.delete(p!.id);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) toast(context, errorText(e), error: true);
                }
              },
            ),
        ],
      ),
      body: PageBody(
        maxWidth: 640,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              if (_searching) ...[
                const LinearProgressIndicator(),
                const Text('Looking up this barcode online…'),
                const SizedBox(height: 8),
              ] else if (_found.isNotEmpty) ...[
                Text(_found),
                const SizedBox(height: 8),
              ],
              ImageField(
                label: 'Add product photo',
                folder: 'shops',
                url: _image,
                onUploaded: (u) => setState(() => _image = u),
              ),
              const SizedBox(height: 16),
              _field(
                'Barcode',
                _barcode,
                enabled: p == null,
                validator: (v) =>
                    v.isEmpty || v.contains('/') ? 'Enter a valid barcode' : null,
                suffix: p == null
                    ? IconButton(
                        tooltip: 'Scan',
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        onPressed: () async {
                          final code = await scanBarcode(context);
                          if (code != null) _barcode.text = code;
                        },
                      )
                    : null,
              ),
              _field('Product name', _name, validator: _required),
              _field('Description', _description, lines: 3),
              StreamBuilder<List<Doc>>(
                stream: _categories,
                builder: (context, snap) {
                  if (!snap.hasData) return const LinearProgressIndicator();
                  final names = {
                    for (final d in snap.data!) '${d.data()!['tag'] ?? d.id}',
                    if (_category.isNotEmpty) _category,
                  };
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String>(
                      initialValue: _category.isEmpty ? null : _category,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final n in names) DropdownMenuItem(value: n, child: Text(n))
                      ],
                      validator: (v) => v == null ? 'Choose a category' : null,
                      onChanged: (v) => _category = v ?? '',
                    ),
                  );
                },
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: _field('MRP (₹)', _mrp, keyboard: decimal, validator: _amount)),
                const SizedBox(width: 12),
                Expanded(
                    child: _field('Selling price (₹)', _selling,
                        helper: 'Empty means MRP',
                        keyboard: decimal,
                        validator: (v) =>
                            _optionalAmount(v) ??
                            (asDouble(v) > asDouble(_mrp.text) ? 'Above MRP' : null))),
              ]),
              _field('Cost price (₹)', _cost, keyboard: decimal, validator: _optionalAmount),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                maintainState: true,
                title: const Text('Customer category prices'),
                subtitle: const Text('Empty means the selling price'),
                childrenPadding: const EdgeInsets.only(top: 8),
                children: [
                  for (final e in tierLabels.entries)
                    _field('${e.value} price (₹)', _tiers[e.key]!,
                        keyboard: decimal,
                        validator: (v) =>
                            _optionalAmount(v) ??
                            (asDouble(v) > asDouble(_mrp.text) ? 'Above MRP' : null)),
                ],
              ),
              _field('Pack size', _pack, helper: 'Shown to customers, e.g. 1 kg'),
              _field('Units in stock', _stock,
                  keyboard: TextInputType.number,
                  helper: 'Leave empty to not track stock',
                  validator: (v) =>
                      v.isEmpty || (int.tryParse(v) ?? -1) >= 0 ? null : 'Whole number, 0 or more'),
              const SizedBox(height: 8),
              BusyButton(label: 'Save product', onPressed: _save, expand: true),
            ]),
          ),
        ),
      ),
    );
  }
}
