import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../widgets/common.dart';

/// Registered customers.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  String _search = '';
  String? _region;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PageHeader('Customers'),
        StreamView<List<Doc>>(
          stream: dataProvider.users(),
          builder: (context, docs) {
            final all = docs.map(UserData.new).toList();
            final regions = {
              for (final u in all)
                if (u.region.isNotEmpty) u.region,
            }.toList()..sort();
            final q = _search.toLowerCase();
            final rows = all
                .where(
                  (u) =>
                      (q.isEmpty ||
                          u.name.toLowerCase().contains(q) ||
                          u.phone.contains(q)) &&
                      (_region == null || u.region == _region),
                )
                .toList();
            return PaginatedDataTable(
              header: Text('${rows.length} customers'),
              showCheckboxColumn: false,
              rowsPerPage: rowsPerPage(rows.length),
              actions: [
                SearchBox(
                  hint: 'Search name or phone',
                  onChanged: (v) => setState(() => _search = v),
                ),
                PopupMenuButton<String?>(
                  icon: Icon(
                    Icons.filter_list,
                    color: _region == null ? null : Colors.blue,
                  ),
                  tooltip: 'Filter by region',
                  onSelected: (v) => setState(() => _region = v),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: null,
                      child: Text('All regions'),
                    ),
                    for (final r in regions)
                      PopupMenuItem(value: r, child: Text(r)),
                  ],
                ),
              ],
              columns: const [
                DataColumn(label: Text('Profile')),
                DataColumn(label: Text('Name')),
                DataColumn(label: Text('Phone')),
                DataColumn(label: Text('Region')),
                DataColumn(label: Text('Pincode')),
              ],
              source: ListTableSource<UserData>(
                rows,
                (u) => [
                  DataCell(Avatar(u.profile)),
                  DataCell(Text(u.name)),
                  DataCell(Text(u.phone)),
                  DataCell(Text(u.region)),
                  DataCell(Text(u.pincode)),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
