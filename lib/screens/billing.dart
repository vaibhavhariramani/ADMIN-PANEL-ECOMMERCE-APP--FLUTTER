import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/billing_repo.dart';
import '../data/club_card.dart';
import '../widgets/common.dart';
import 'receipt.dart';

final _money = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);
String money(num v) => _money.format(v);

/// Counter billing. A USB or Bluetooth barcode scanner types a code and
/// presses Enter: a product barcode adds the product, a club card QR attaches
/// the customer's card, which sets their category prices and collects points
/// when the bill is paid.
class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final _lines = <BillLine>[];
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  final _phone = TextEditingController();
  final _keys = StringBuffer();
  DateTime? _keysAt;
  ClubCard? _card;
  String _tier = '';
  bool _busy = false;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _code.dispose();
    _codeFocus.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red.shade700 : null,
        ),
      );
  }

  /// Keeps a scanner working when no text field has focus, for example after
  /// a button was clicked. The keys are collected here rather than handed to
  /// a field, so no character goes astray; Enter looks the code up.
  bool _onKey(KeyEvent e) {
    if (!mounted || !_visible || e is! KeyDownEvent) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null &&
        focused.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }
    final now = DateTime.now();
    if (_keysAt != null && now.difference(_keysAt!).inSeconds >= 1) {
      _keys.clear();
    }
    _keysAt = now;
    if (e.logicalKey == LogicalKeyboardKey.enter ||
        e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final code = _keys.toString();
      _keys.clear();
      if (code.trim().isEmpty) return false;
      _lookup(code);
      return true;
    }
    final char = e.character;
    if (char == null || char.length != 1 || char.codeUnitAt(0) < 0x21) {
      return false;
    }
    _keys.write(char);
    return true;
  }

  Future<void> _lookup(String raw) async {
    final code = raw.trim();
    _code.clear();
    if (code.isEmpty || _busy) return;
    final card = clubCardNumber(code);
    if (card != null) return _attachCard(card);
    final product = await BillingRepo.findProduct(code);
    if (!mounted) return;
    if (product == null) {
      _toast('No product with barcode $code', error: true);
      return;
    }
    setState(() {
      final same = _lines.where((l) => l.productId == product.id);
      if (same.isEmpty) {
        _lines.add(BillLine.fromProduct(product));
      } else {
        same.first.count++;
      }
    });
  }

  Future<void> _attachCard(String id) async {
    final card = await BillingRepo.clubCard(id);
    if (!mounted) return;
    if (card == null) {
      _toast('Club card $id not found', error: true);
      return;
    }
    setState(() {
      _card = card;
      _tier = card.tier;
    });
    _toast('Club card ${card.id}: ${card.tierLabel}, ${card.available} points');
  }

  void _phoneScanned(String text) {
    final hit = clubCardInside(text);
    if (hit == null) return;
    _phone.text = hit.rest;
    _attachCard(hit.card);
  }

  Future<void> _checkout() async {
    final phone = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (phone.isNotEmpty && phone.length != 10) {
      _toast('Enter a 10-digit phone number, or leave it empty.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final lines = List.of(_lines);
      final tier = _tier;
      final card = _card;
      final sale = await BillingRepo.checkout(
        lines: lines,
        tier: tier,
        phone: phone,
        cardId: card?.id,
      );
      if (!mounted) return;
      setState(() {
        _lines.clear();
        _phone.clear();
        _card = null;
        _tier = '';
      });
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ReceiptScreen(
            saleId: sale.id,
            lines: lines,
            tier: tier,
            phone: phone,
            cardId: card?.id ?? '',
            points: sale.points,
          ),
        ),
      );
    } catch (e) {
      if (mounted) _toast('Bill not saved: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _line(BillLine l) => Card(
    child: ListTile(
      title: Text(l.name),
      subtitle: Text(
        '${money(l.priceFor(_tier))} × ${l.count} = '
        '${money(l.priceFor(_tier) * l.count)}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l.count == 1 ? 'Remove' : 'Decrease',
            icon: Icon(
              l.count == 1 ? Icons.delete_outline : Icons.remove_circle_outline,
            ),
            onPressed: () =>
                setState(() => l.count == 1 ? _lines.remove(l) : l.count--),
          ),
          Text('${l.count}'),
          IconButton(
            tooltip: 'Increase',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => setState(() => l.count++),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    _visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    final total = billTotal(_lines, _tier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: PageHeader('New bill'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _code,
            focusNode: _codeFocus,
            onSubmitted: (v) {
              _lookup(v);
              _codeFocus.requestFocus();
            },
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.qr_code_scanner),
              hintText: 'Scan or type a barcode or club card',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: _lines.isEmpty
              ? const Center(
                  child: Text('Scan a product barcode to start a bill'),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [for (final l in _lines.reversed) _line(l)],
                ),
        ),
        if (_lines.isNotEmpty)
          Material(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('tier-$_tier'),
                          initialValue: _tier,
                          decoration: const InputDecoration(
                            labelText: 'Customer category',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Regular'),
                            ),
                            for (final e in tierLabels.entries)
                              DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                          ],
                          onChanged: (v) => setState(() => _tier = v ?? ''),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          onSubmitted: _phoneScanned,
                          onChanged: (v) {
                            if (clubCardInside(v) != null &&
                                RegExp(r'[A-Za-z]{2,5}\d{12}').hasMatch(v)) {
                              _phoneScanned(v);
                            }
                          },
                          decoration: const InputDecoration(
                            labelText: 'Customer phone (optional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_card != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: InputChip(
                        avatar: const Icon(Icons.card_membership, size: 18),
                        label: Text(
                          'Points to ${_card!.id} · ${_card!.tierLabel}'
                          ' · ${_card!.available} pts',
                        ),
                        onDeleted: () => setState(() => _card = null),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          money(total),
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _busy ? null : _checkout,
                        icon: const Icon(Icons.check),
                        label: const Text('Paid · checkout'),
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
}
