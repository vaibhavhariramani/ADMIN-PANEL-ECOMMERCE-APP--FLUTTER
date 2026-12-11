import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';

/// Searchable product chooser. Returns null if dismissed.
Future<List<Product>?> pickProducts(BuildContext context, {required bool multiple}) =>
    Navigator.push<List<Product>>(
      context,
      MaterialPageRoute(
          fullscreenDialog: true, builder: (_) => _ProductPicker(multiple: multiple)),
    );

class _ProductPicker extends StatefulWidget {
  const _ProductPicker({required this.multiple});
  final bool multiple;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  String _query = '';
  final _selected = <String, Product>{};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.multiple ? 'Choose products' : 'Find product')),
      body: Column(children: [
        SearchField(hint: 'Name or barcode', onChanged: (q) => setState(() => _query = q)),
        Expanded(
          child: Live<List<Product>>(
            stream: ProductRepo.watch,
            builder: (context, all) => CardList<Product>(
              items: all.where((p) => p.matches(_query)).toList(),
              empty: const EmptyState(icon: Icons.search_off, title: 'No matching products'),
              itemBuilder: (context, p) {
                void toggle() {
                  if (!widget.multiple) {
                    Navigator.pop(context, [p]);
                    return;
                  }
                  setState(() => _selected.containsKey(p.id)
                      ? _selected.remove(p.id)
                      : _selected[p.id] = p);
                }

                return Card(
                  child: ListTile(
                    leading: NetThumb(p.image, size: 44),
                    title: Text(p.name),
                    subtitle: Text('${money(p.selling)}  ·  MRP ${money(p.mrp)}'),
                    trailing: widget.multiple
                        ? Checkbox(
                            value: _selected.containsKey(p.id), onChanged: (_) => toggle())
                        : const Icon(Icons.add_rounded),
                    onTap: toggle,
                  ),
                );
              },
            ),
          ),
        ),
      ]),
      floatingActionButton: _selected.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.pop(context, _selected.values.toList()),
              label: Text('Add ${_selected.length}'),
              icon: const Icon(Icons.check_rounded),
            ),
    );
  }
}
