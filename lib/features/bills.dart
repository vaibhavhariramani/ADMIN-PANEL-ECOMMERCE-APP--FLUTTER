import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'invoice.dart';
import 'billing.dart';

/// Super admin: approval queue and history.
/// Employee: the bills they sent for approval.
class BillsPage extends StatelessWidget {
  const BillsPage({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) {
    Widget requests(bool pending) => Live<List<InvoiceRequest>>(
      stream: () => BillRepo.requests(session),
      builder:
          (context, all) => CardList<InvoiceRequest>(
            items:
                all.where((r) => (r.status == 'pending') == pending).toList(),
            empty: EmptyState(
              icon: pending ? Icons.task_alt_rounded : Icons.history_rounded,
              title:
                  pending
                      ? 'Nothing waiting for approval'
                      : 'No reviewed bills yet',
            ),
            itemBuilder:
                (context, r) => _RequestCard(request: r, session: session),
          ),
    );

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(tabs: [Tab(text: 'Pending'), Tab(text: 'Reviewed')]),
          Expanded(
            child: TabBarView(children: [requests(true), requests(false)]),
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.session});
  final InvoiceRequest request;
  final Session session;

  String get _summary =>
      '${request.byName} · ${request.itemCount} item${request.itemCount == 1 ? '' : 's'} · ${dateTime(request.createdAt)}';

  Widget get _title => Row(
    children: [
      Expanded(
        child: Text(
          money(request.total),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      StatusChip(request.status),
    ],
  );

  Future<void> _invoice(BuildContext context) async {
    try {
      final lines = await BillRepo.walkInLines(request.approvedOrderId);
      if (!context.mounted) return;
      await showInvoice(
        context,
        number: request.approvedOrderId,
        lines: lines.isEmpty ? request.lines : lines,
        phone: request.phone,
        date: request.reviewedAt,
      );
    } catch (e) {
      if (context.mounted) toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = request;
    if (session.isAdmin && r.status == 'pending') {
      return Card(
        child: ListTile(
          title: _title,
          subtitle: Text('$_summary\nTap to review'),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => BillingPage(session: session, request: r),
                ),
              ),
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        title: _title,
        subtitle: Text(_summary),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in r.lines) _LineRow(l),
          const Divider(height: 20),
          if (r.phone.isNotEmpty) Text('Customer: ${r.phone}'),
          if (r.cardId.isNotEmpty) Text('Loyalty card: ${r.cardId}'),
          if (r.reviewedByName.isNotEmpty)
            Text('Reviewed by ${r.reviewedByName}'),
          if (r.rejectionReason.isNotEmpty)
            Text('Reason: ${r.rejectionReason}'),
          if (session.isAdmin && r.approvedOrderId.isNotEmpty)
            TextButton.icon(
              onPressed: () => _invoice(context),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Open invoice'),
            ),
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow(this.line);
  final BillLine line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text('${line.name} × ${line.count}')),
        Text(money(line.total)),
      ],
    ),
  );
}
