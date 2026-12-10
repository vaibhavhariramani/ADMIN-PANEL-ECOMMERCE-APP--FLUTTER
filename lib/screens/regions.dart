import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../widgets/common.dart';

/// Service regions (city, area, pincode and delivery charge).
class RegionsScreen extends StatefulWidget {
  const RegionsScreen({super.key});

  @override
  State<RegionsScreen> createState() => _RegionsScreenState();
}

class _RegionsScreenState extends State<RegionsScreen> {
  String _search = '';

  bool _matches(Doc d) {
    final q = _search.toLowerCase();
    return q.isEmpty ||
        d.str('city').toLowerCase().contains(q) ||
        d.str('region').toLowerCase().contains(q) ||
        d.str('pincode').contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PageHeader('Service Regions'),
        StreamView<List<Doc>>(
          stream: dataProvider.regions(),
          builder: (context, docs) {
            final rows = docs.where(_matches).toList();
            return PaginatedDataTable(
              header: const Text('Region details'),
              showCheckboxColumn: false,
              rowsPerPage: rowsPerPage(rows.length),
              actions: [
                SearchBox(
                  hint: 'Search regions',
                  onChanged: (v) => setState(() => _search = v),
                ),
                FilledButton.icon(
                  onPressed: _addRegion,
                  icon: const Icon(Icons.add),
                  label: const Text('Add region'),
                ),
              ],
              columns: const [
                DataColumn(label: Text('City')),
                DataColumn(label: Text('Region')),
                DataColumn(label: Text('Delivery charge'), numeric: true),
                DataColumn(label: Text('Pincode')),
                DataColumn(label: Text('')),
              ],
              source: ListTableSource<Doc>(
                rows,
                (d) => [
                  DataCell(Text(d.str('city'))),
                  DataCell(Text(d.str('region'))),
                  DataCell(Text(d.str('delivery'))),
                  DataCell(Text(d.str('pincode'))),
                  DataCell(
                    IconButton(
                      tooltip: 'Delete region',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(d),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _delete(Doc d) async {
    if (!await confirm(context, 'Delete region ${d.str('region')}?')) return;
    if (!mounted) return;
    await runWithProgress(
      context,
      () => d.reference.delete(),
      success: 'Region deleted',
    );
  }

  Future<void> _addRegion() async {
    final city = TextEditingController();
    final region = TextEditingController();
    final pincode = TextEditingController();
    final charge = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add region'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LabeledField('City', city, validator: requiredField),
                LabeledField('Region / area', region, validator: requiredField),
                LabeledField('Pincode', pincode, validator: requiredField),
                LabeledField(
                  'Delivery charge',
                  charge,
                  number: true,
                  validator: numberField,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Add region'),
          ),
        ],
      ),
    );
    if (save != true || !mounted) return;
    await runWithProgress(
      context,
      () => dataProvider.col(Collections.regions).add({
        'city': city.text.trim(),
        'region': region.text.trim(),
        'delivery': asNum(charge.text),
        'pincode': pincode.text.trim(),
      }),
      success: 'Region added',
    );
  }
}
