import 'package:flutter/material.dart';

import '../data/club_card.dart';
import '../data/data_provider.dart';
import '../data/models.dart';
import '../services/image_upload.dart';
import '../widgets/common.dart';

/// Editable product fields shared by the New Product wizard and the product
/// edit page.
class ProductDraft {
  ProductDraft();

  ProductDraft.fromDoc(Doc d)
    : imageUrl = d.str('image'),
      categories = asStringList(d.map['category']),
      tags = asStringList(d.map['tags']),
      pincodes = asStringList(d.map['pincode']) {
    name.text = d.str('name');
    description.text = d.str('description');
    quantity.text = d.str('quantity');
    mrp.text = d.str('mrp');
    price.text = d.str('price');
    selling.text = d.str('selling');
    barcode.text = d.str('barcode');
    final prices = (d.map['tierPrices'] as Map?) ?? const {};
    for (final e in tierPrices.entries) {
      final v = asNum(prices[e.key]);
      if (v > 0) e.value.text = '$v';
    }
  }

  final name = TextEditingController();
  final description = TextEditingController();
  final quantity = TextEditingController();
  final mrp = TextEditingController();
  final price = TextEditingController();
  final selling = TextEditingController();
  final barcode = TextEditingController();

  /// Optional price per customer category; empty means the selling price.
  final tierPrices = {
    for (final k in tierLabels.keys) k: TextEditingController(),
  };
  String imageUrl = '';
  PickedImage? image;
  List<String> categories = [];
  List<String> tags = [];
  List<String> pincodes = [];

  /// Uploads a newly picked image (if any) and returns the Firestore fields.
  Future<Map<String, dynamic>> toFields() async {
    if (image != null) imageUrl = await uploadImage(image!, 'products');
    final productName = name.text.trim();
    return {
      'name': productName,
      'description': description.text.trim(),
      'quantity': quantity.text.trim(),
      'mrp': asNum(mrp.text),
      'price': asNum(price.text),
      'selling': asNum(selling.text),
      'image': imageUrl,
      'category': categories,
      'tags': tags,
      'pincode': pincodes,
      'search': DataProvider.searchKeywords(productName),
      'barcode': barcode.text.trim(),
      'tierPrices': {
        for (final e in tierPrices.entries)
          if (asNum(e.value.text) > 0) e.key: asNum(e.value.text),
      },
    };
  }

  void dispose() {
    for (final c in [
      name,
      description,
      quantity,
      mrp,
      price,
      selling,
      barcode,
      ...tierPrices.values,
    ]) {
      c.dispose();
    }
  }
}

/// Lets the admin pick several values from a Firestore collection as chips.
class ChipPicker extends StatelessWidget {
  const ChipPicker({
    super.key,
    required this.label,
    required this.stream,
    required this.field,
    required this.selected,
    required this.onChanged,
  });
  final String label;
  final Stream<List<Doc>> stream;
  final String field;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          StreamView<List<Doc>>(
            stream: stream,
            builder: (context, docs) {
              final options = <String>{
                for (final d in docs)
                  if (d.str(field).isNotEmpty) d.str(field),
                ...selected,
              }.toList();
              if (options.isEmpty) {
                return const Text(
                  'Nothing to choose yet.',
                  style: TextStyle(color: Colors.grey),
                );
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in options)
                    FilterChip(
                      label: Text(o),
                      selected: selected.contains(o),
                      onSelected: (on) => onChanged(
                        on
                            ? [...selected, o]
                            : selected.where((s) => s != o).toList(),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Step 1 fields: name, description and image.
class ProductDetailsFields extends StatelessWidget {
  const ProductDetailsFields({
    super.key,
    required this.draft,
    required this.onChanged,
  });
  final ProductDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Column(
            children: [
              LabeledField(
                'Product name',
                draft.name,
                validator: requiredField,
              ),
              LabeledField('Description', draft.description, maxLines: 3),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ImagePickBox(
              label: 'Product image',
              image: draft.image,
              url: draft.imageUrl,
              height: 170,
              onPick: () async {
                final i = await pickImage();
                if (i != null) {
                  draft.image = i;
                  onChanged();
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

class ProductFilterFields extends StatelessWidget {
  const ProductFilterFields({
    super.key,
    required this.draft,
    required this.onChanged,
  });
  final ProductDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChipPicker(
          label: 'Categories',
          stream: dataProvider.categories(),
          field: 'name',
          selected: draft.categories,
          onChanged: (v) {
            draft.categories = v;
            onChanged();
          },
        ),
        ChipPicker(
          label: 'Sub-categories',
          stream: dataProvider.subTags(),
          field: 'name',
          selected: draft.tags,
          onChanged: (v) {
            draft.tags = v;
            onChanged();
          },
        ),
      ],
    );
  }
}

class ProductPriceFields extends StatelessWidget {
  const ProductPriceFields({super.key, required this.draft});
  final ProductDraft draft;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: LabeledField(
                'Pack size / quantity',
                draft.quantity,
                hint: 'e.g. 1 kg',
                validator: requiredField,
              ),
            ),
            Expanded(
              child: LabeledField(
                'M.R.P',
                draft.mrp,
                number: true,
                validator: numberField,
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: LabeledField(
                'Purchase price',
                draft.price,
                number: true,
                validator: numberField,
              ),
            ),
            Expanded(
              child: LabeledField(
                'Selling price',
                draft.selling,
                number: true,
                validator: numberField,
              ),
            ),
          ],
        ),
        LabeledField(
          'Barcode (for counter billing)',
          draft.barcode,
          hint: 'Scan it here or type it',
        ),
        Row(
          children: [
            for (final e in tierLabels.entries)
              Expanded(
                child: LabeledField(
                  '${e.value} price',
                  draft.tierPrices[e.key]!,
                  hint: 'Empty = selling price',
                  number: true,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class ProductRegionFields extends StatelessWidget {
  const ProductRegionFields({
    super.key,
    required this.draft,
    required this.onChanged,
  });
  final ProductDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return ChipPicker(
      label: 'Available in pincodes',
      stream: dataProvider.regions(),
      field: 'pincode',
      selected: draft.pincodes,
      onChanged: (v) {
        draft.pincodes = v;
        onChanged();
      },
    );
  }
}
