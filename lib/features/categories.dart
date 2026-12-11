import 'package:flutter/material.dart';

import '../core/image_field.dart';
import '../core/session.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key, required this.session});
  final Session session;

  void _edit(BuildContext context, Doc? doc) => Navigator.push(context,
      MaterialPageRoute<void>(builder: (_) => _CategoryEditor(session: session, doc: doc)));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Live<List<Doc>>(
          stream: CategoryRepo.watch,
          builder: (context, docs) => CardList<Doc>(
            items: docs,
            empty:
                const EmptyState(icon: Icons.category_outlined, title: 'No categories yet'),
            itemBuilder: (context, d) => Card(
              child: ListTile(
                leading: NetThumb('${d.data()!['icon'] ?? ''}',
                    size: 44, icon: Icons.category_outlined),
                title: Text('${d.data()!['name'] ?? d.id}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Position ${d.data()!['index'] ?? '—'}'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _edit(context, d),
              ),
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => _edit(context, null),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add category'),
        ),
      );
}

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({required this.session, this.doc});
  final Session session;
  final Doc? doc;

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  late final Map<String, dynamic> _data = widget.doc?.data() ?? {};
  late final _name =
      TextEditingController(text: widget.doc == null ? '' : widget.doc!.id);
  late final _index = TextEditingController(text: '${_data['index'] ?? ''}');
  late String _icon = '${_data['icon'] ?? ''}';
  late String _image = '${_data['image'] ?? ''}';

  @override
  void dispose() {
    _name.dispose();
    _index.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) throw Exception('Enter a name.');
    // Renaming deletes the old document, which only a super admin may do.
    await CategoryRepo.save(
      oldId: widget.doc?.id,
      name: _name.text.trim(),
      index: _index.text.trim(),
      icon: _icon,
      image: _image,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final canRename = widget.doc == null || widget.session.isAdmin;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.doc == null ? 'Add category' : 'Edit category'),
        actions: [
          if (widget.doc != null && widget.session.isAdmin)
            IconButton(
              tooltip: 'Delete category',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirm(context,
                    title: 'Delete ${widget.doc!.id}?',
                    message: 'Its products stay, but lose this section in the shop app.',
                    action: 'Delete',
                    destructive: true)) {
                  return;
                }
                try {
                  await CategoryRepo.delete(widget.doc!.id);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) toast(context, errorText(e), error: true);
                }
              },
            ),
        ],
      ),
      body: PageBody(
        maxWidth: 560,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
            controller: _name,
            enabled: canRename,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _index,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Position in the shop app'),
          ),
          const SizedBox(height: 12),
          ImageField(
              label: 'Icon',
              folder: 'icons',
              url: _icon,
              height: 120,
              onUploaded: (u) => setState(() => _icon = u)),
          const SizedBox(height: 12),
          ImageField(
              label: 'Cover image',
              folder: 'category',
              url: _image,
              onUploaded: (u) => setState(() => _image = u)),
          const SizedBox(height: 20),
          BusyButton(label: 'Save category', onPressed: _save, expand: true),
        ]),
      ),
    );
  }
}
