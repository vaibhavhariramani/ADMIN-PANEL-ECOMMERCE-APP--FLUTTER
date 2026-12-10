import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../widgets/common.dart';

/// Registered delivery staff.
class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({super.key});

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PageHeader('Delivery staff'),
        StreamView<List<Doc>>(
          stream: dataProvider.employees(),
          builder: (context, docs) {
            final q = _search.toLowerCase();
            final rows = docs
                .map(EmployeeData.new)
                .where(
                  (e) =>
                      q.isEmpty ||
                      e.name.toLowerCase().contains(q) ||
                      e.phone.contains(q),
                )
                .toList();
            return PaginatedDataTable(
              header: Text('${rows.length} delivery partners'),
              showCheckboxColumn: false,
              rowsPerPage: rowsPerPage(rows.length),
              actions: [
                SearchBox(
                  hint: 'Search name or phone',
                  onChanged: (v) => setState(() => _search = v),
                ),
              ],
              columns: const [
                DataColumn(label: Text('Profile')),
                DataColumn(label: Text('Name')),
                DataColumn(label: Text('Email')),
                DataColumn(label: Text('Phone')),
                DataColumn(label: Text('Role')),
                DataColumn(label: Text('Vehicle no.')),
                DataColumn(label: Text('Licence')),
              ],
              source: ListTableSource<EmployeeData>(
                rows,
                (e) => [
                  DataCell(Avatar(e.image)),
                  DataCell(Text(e.name)),
                  DataCell(Text(e.mail)),
                  DataCell(Text(e.phone)),
                  DataCell(Text(e.role)),
                  DataCell(Text(e.vehicleNo)),
                  DataCell(Text(e.licence)),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
