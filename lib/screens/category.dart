import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../services/image_upload.dart';
import '../widgets/common.dart';

/// Product categories and their sub-categories (tags).
class CategoryScreen extends StatelessWidget {
  const CategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeader(
          'Categories',
          actions: [
            FilledButton.icon(
              onPressed: () => _addCategory(context),
              icon: const Icon(Icons.add),
              label: const Text('Add category'),
            ),
          ],
        ),
        StreamView<List<Doc>>(
          stream: dataProvider.categories(),
          builder: (context, docs) {
            if (docs.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('No categories yet.')),
                ),
              );
            }
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [for (final d in docs) _CategoryCard(d)],
            );
          },
        ),
      ],
    );
  }

  Future<void> _addCategory(BuildContext context) async {
    final result = await showDialog<_CategoryInput>(
      context: context,
      builder: (_) => const _CategoryDialog(),
    );
    if (result == null || !context.mounted) return;
    await runWithProgress(context, () async {
      final image = await uploadImage(result.image, 'category');
      final icon = await uploadImage(result.icon, 'icon');
      await dataProvider.col(Collections.category).add({
        'index': result.index,
        'name': result.name,
        'tag': result.name,
        'icon': icon,
        'image': image,
        'tags': <Map<String, dynamic>>[],
      });
    }, success: 'Category added');
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard(this.doc);
  final Doc doc;

  List<Map<String, dynamic>> get _tags => [
    for (final t in (doc.map['tags'] as List? ?? const []))
      if (t is Map) Map<String, dynamic>.from(t),
  ];

  @override
  Widget build(BuildContext context) {
    final tags = _tags;
    return SizedBox(
      width: 320,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 140, child: NetImage(doc.str('image'))),
            ListTile(
              leading: SizedBox(
                width: 40,
                height: 40,
                child: NetImage(doc.str('icon')),
              ),
              title: Text(
                doc.str('name'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('Position ${doc.str('index')}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Add sub-category',
                    icon: const Icon(Icons.add),
                    onPressed: () => _addSub(context),
                  ),
                  IconButton(
                    tooltip: 'Delete category',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (tags.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'No sub-categories',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            for (final t in tags)
              ListTile(
                dense: true,
                leading: SizedBox(
                  width: 32,
                  height: 32,
                  child: NetImage(asString(t['image'])),
                ),
                title: Text(asString(t['name'])),
                trailing: IconButton(
                  tooltip: 'Delete sub-category',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => _deleteSub(context, t),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    if (!await confirm(
      context,
      'Delete category ${doc.str('name')}? Products keep their tags.',
    )) {
      return;
    }
    if (!context.mounted) return;
    await runWithProgress(
      context,
      () => doc.reference.delete(),
      success: 'Category deleted',
    );
  }

  Future<void> _deleteSub(BuildContext context, Map<String, dynamic> t) async {
    if (!await confirm(context, 'Delete sub-category ${t['name']}?')) return;
    if (!context.mounted) return;
    await runWithProgress(context, () async {
      await doc.reference.update({
        'tags': FieldValue.arrayRemove([t]),
      });
      final dupes = await dataProvider
          .col(Collections.tags)
          .where('name', isEqualTo: t['name'])
          .get();
      for (final d in dupes.docs) {
        await d.reference.delete();
      }
    }, success: 'Sub-category deleted');
  }

  Future<void> _addSub(BuildContext context) async {
    final result = await showDialog<_SubInput>(
      context: context,
      builder: (_) => _SubCategoryDialog(category: doc.str('name')),
    );
    if (result == null || !context.mounted) return;
    await runWithProgress(context, () async {
      final url = await uploadImage(result.image, 'icon');
      final tag = {'name': result.name, 'image': url};
      await dataProvider.col(Collections.tags).add(tag);
      await doc.reference.update({
        'tags': FieldValue.arrayUnion([tag]),
      });
    }, success: 'Sub-category added');
  }
}

class _CategoryInput {
  _CategoryInput(this.name, this.index, this.image, this.icon);
  final String name;
  final int index;
  final PickedImage image;
  final PickedImage icon;
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog();

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _name = TextEditingController();
  final _index = TextEditingController();
  final _form = GlobalKey<FormState>();
  PickedImage? _image;
  PickedImage? _icon;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add category'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ImagePickBox(
                        label: 'Cover image',
                        image: _image,
                        height: 120,
                        onPick: () async {
                          final i = await pickImage();
                          if (i != null) setState(() => _image = i);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ImagePickBox(
                        label: 'Icon',
                        image: _icon,
                        height: 120,
                        onPick: () async {
                          final i = await pickImage();
                          if (i != null) setState(() => _icon = i);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LabeledField('Name', _name, validator: requiredField),
                LabeledField(
                  'Position (sort order)',
                  _index,
                  number: true,
                  validator: numberField,
                ),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            if (_image == null || _icon == null) {
              setState(() => _error = 'Pick a cover image and an icon.');
              return;
            }
            Navigator.pop(
              context,
              _CategoryInput(
                _name.text.trim(),
                asNum(_index.text).toInt(),
                _image!,
                _icon!,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _SubInput {
  _SubInput(this.name, this.image);
  final String name;
  final PickedImage image;
}

class _SubCategoryDialog extends StatefulWidget {
  const _SubCategoryDialog({required this.category});
  final String category;

  @override
  State<_SubCategoryDialog> createState() => _SubCategoryDialogState();
}

class _SubCategoryDialogState extends State<_SubCategoryDialog> {
  final _name = TextEditingController();
  final _form = GlobalKey<FormState>();
  PickedImage? _image;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add sub-category to ${widget.category}'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ImagePickBox(
                label: 'Icon',
                image: _image,
                height: 120,
                onPick: () async {
                  final i = await pickImage();
                  if (i != null) setState(() => _image = i);
                },
              ),
              LabeledField('Name', _name, validator: requiredField),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            if (_image == null) {
              setState(() => _error = 'Pick an icon.');
              return;
            }
            Navigator.pop(context, _SubInput(_name.text.trim(), _image!));
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
