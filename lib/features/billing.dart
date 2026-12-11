import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format.dart';
import '../core/camera_strip.dart';
import '../core/scan_gate.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/club_card.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'invoice.dart';
import 'loyalty.dart';
import 'product_picker.dart';
import 'products.dart';

class BillingPage extends StatefulWidget {
  const BillingPage({super.key, required this.session, this.request});
  final Session session;

  /// An employee's bill being reviewed; the page then opens pre-filled and
  /// checking out approves it.
  final InvoiceRequest? request;

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  final _lines = <BillLine>[];
  final _code = TextEditingController();
  final _phone = TextEditingController();
  final _codeFocus = FocusNode();
  String? _card;
  ClubCard? _cardInfo;
  final _gate = ScanGate();
  bool _visible = true;
  final _keys = StringBuffer();
  DateTime? _keysAt;
  static const _keyGap = Duration(seconds: 1);
  bool _looking = false;
  bool _adding = false;
  bool _saving = false;
  String _tier = '';
  late bool _camera = widget.request == null;

  Session get _session => widget.session;
  InvoiceRequest? get _request => widget.request;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    final r = _request;
    if (r == null) return;
    _lines.addAll([for (final l in r.lines) BillLine.fromMap(l.toMap())]);
    _phone.text = r.phone;
    if (r.cardId.isNotEmpty) {
      _card = r.cardId;
      // Applies the card's customer category to the employee's bill.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _attachCard(r.cardId),
      );
    }
  }

  /// Keeps a USB/Bluetooth scanner working when no text field has focus,
  /// for example after the cashier tapped a button. The keys are collected
  /// here, not handed to a field, so no character can go astray, and Enter
  /// looks the code up as if it had been typed in the barcode box.
  bool _onKey(KeyEvent e) {
    if (!mounted || !_visible || e is! KeyDownEvent) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null &&
        focused.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false; // A field has the keys and handles Enter itself.
    }
    final now = DateTime.now();
    if (_keysAt != null && now.difference(_keysAt!) > _keyGap) _keys.clear();
    _keysAt = now;
    if (e.logicalKey == LogicalKeyboardKey.enter ||
        e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final code = _keys.toString();
      _keys.clear();
      if (code.trim().isEmpty) return false;
      _lookup(code, typed: false);
      return true;
    }
    final char = e.character;
    if (char == null || char.length != 1 || char.codeUnitAt(0) < 0x21) {
      return false;
    }
    _keys.write(char);
    return true;
  }

  /// Attaches a club card: points go to it at checkout, and its customer
  /// category sets the prices.
  Future<void> _attachCard(String id) async {
    final card = await CustomerRepo.clubCard(id);
    if (!mounted) return;
    if (card == null) {
      toast(context, 'Club card $id not found', error: true);
      return;
    }
    setState(() {
      _card = card.id;
      _cardInfo = card;
      if (card.tier.isNotEmpty) _tier = card.tier;
    });
    if (card.tier.isNotEmpty) _reprice();
    toast(
      context,
      'Club card ${card.id}: ${card.tierLabel}, ${card.available} points',
    );
  }

  /// A scan that landed in the phone box.
  void _phoneScanned(String text) {
    final hit = clubCardInside(text);
    if (hit == null) return;
    _phone.text = hit.rest;
    _attachCard(hit.card);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _code.dispose();
    _phone.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _add(BillLine line) {
    setState(() {
      final same = _lines.where(
        (l) => l.barcode.isNotEmpty && l.barcode == line.barcode,
      );
      if (same.isEmpty) {
        _lines.add(line);
      } else {
        same.first.count += line.count;
      }
    });
    if (_tier.isNotEmpty) _reprice();
  }

  /// Applies the customer category's prices, leaving hand-set ones alone.
  Future<void> _reprice() async {
    for (final line in _lines.toList()) {
      if (line.manual || line.barcode.isEmpty) continue;
      final product = await ProductRepo.lookup(line.barcode);
      if (!mounted) return;
      setState(() => line.price = product?.tierPrice(_tier) ?? line.basePrice);
    }
  }

  Future<void> _editPrice(BillLine line) async {
    final text = await askText(
      context,
      title: line.name,
      label: 'Price each (₹)',
      initial: '${line.price}',
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      action: 'Next',
    );
    if (text == null || !mounted) return;
    final price = round2(asDouble(text));
    if (price <= 0 || (line.mrp > 0 && price > line.mrp)) {
      toast(
        context,
        'Enter a price above zero and not above MRP.',
        error: true,
      );
      return;
    }
    try {
      final product =
          line.barcode.isEmpty ? null : await ProductRepo.lookup(line.barcode);
      var permanent = false;
      if (product != null) {
        if (!mounted) return;
        final who =
            _tier.isEmpty ? 'everyone' : '${tierLabels[_tier]} customers';
        final choice = await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: Text('Use ${money(price)} how?'),
                content: Text(
                  'A permanent change sets this price for $who from now on.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('This bill only'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Permanent change'),
                  ),
                ],
              ),
        );
        if (choice == null) return;
        permanent = choice;
      }
      if (permanent) {
        await ProductRepo.setPrice(product!.id, price, tier: _tier);
      }
      if (!mounted) return;
      setState(() {
        line.price = price;
        line.manual = true;
        if (permanent && _tier.isEmpty) line.basePrice = price;
      });
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  Future<void> _reject() async {
    final reason = await askText(
      context,
      title: 'Reject bill',
      label: 'Reason (optional)',
      action: 'Reject',
    );
    if (reason == null) return;
    try {
      await BillRepo.reject(_session, _request!.id, reason);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  /// Handles typed input, USB/Bluetooth scanners (which type then press
  /// enter) and camera scans.
  Future<void> _lookup(String raw, {bool typed = true}) async {
    final code = raw.trim();
    if (code.isEmpty || _saving) return;
    // Keeps a USB scanner typing into the field; a camera scan must not pop
    // up the keyboard over the viewfinder.
    if (typed) {
      _code.clear();
      _codeFocus.requestFocus();
    }
    setState(() => _looking = true);
    try {
      final card = clubCardNumber(code);
      if (card != null) {
        await _attachCard(card);
        return;
      }
      final product = await ProductRepo.lookup(code);
      if (!mounted) return;
      if (product == null) {
        await _addNewProduct(code);
      } else {
        _add(BillLine.fromProduct(product));
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _looking = false);
    }
  }

  /// An unknown barcode: add it to the catalogue, then to this bill.
  Future<void> _addNewProduct(String code) async {
    if (_adding || code.contains('/')) return;
    _adding = true;
    final saved = await Navigator.push<Product>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ProductEditor(session: _session, barcode: code),
      ),
    );
    _adding = false;
    _gate.accept(code, DateTime.now());
    if (mounted && saved != null) _add(BillLine.fromProduct(saved));
  }

  Future<void> _browse() async {
    final picked = await pickProducts(context, multiple: false);
    if (picked != null && picked.isNotEmpty) {
      _add(BillLine.fromProduct(picked.first));
    }
  }

  Future<void> _custom() async {
    final form = GlobalKey<FormState>();
    var name = '';
    var price = '';
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Custom item'),
            content: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Item name'),
                    onChanged: (v) => name = v.trim(),
                    validator: (_) => name.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Price (₹)'),
                    onChanged: (v) => price = v,
                    validator:
                        (_) => asDouble(price) > 0 ? null : 'Enter a price',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) {
                    Navigator.pop(context, true);
                  }
                },
                child: const Text('Add'),
              ),
            ],
          ),
    );
    if (ok == true) {
      _add(
        BillLine(
          barcode: '',
          name: name,
          mrp: asDouble(price),
          price: asDouble(price),
        ),
      );
    }
  }

  void _reset() => setState(() {
    _lines.clear();
    _phone.clear();
    _card = null;
    _cardInfo = null;
    _tier = '';
  });

  Future<void> _checkout() async {
    setState(() => _saving = true);
    try {
      await _saveBill();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveBill() async {
    final phone = _phone.text.trim();
    if (phone.isNotEmpty && phoneKey(phone).length != 10) {
      toast(
        context,
        'Enter a 10-digit phone number, or leave it empty.',
        error: true,
      );
      return;
    }
    final lines = [for (final l in _lines) BillLine.fromMap(l.toMap())];

    if (!_session.isAdmin) {
      await BillRepo.submitForApproval(
        session: _session,
        lines: lines,
        phone: phone,
        cardId: _card,
      );
      if (!mounted) return;
      _reset();
      toast(context, 'Sent to the super admin for approval.');
      return;
    }

    final total = billTotal(lines);
    final card = _card;
    final cardInfo = _cardInfo;
    final tier = _tier;
    final navigator = Navigator.of(context);
    final id = await BillRepo.finalize(
      session: _session,
      lines: lines,
      phone: phone,
      tier: tier,
      requestId: _request?.id,
      cardId: card,
    );
    // The category picked for a card holder is kept on the card, so the
    // next scan of the same card applies it.
    if (cardInfo != null && cardInfo.tier != tier) {
      try {
        await CustomerRepo.setCardTier(cardInfo.id, tier);
      } catch (e) {
        if (mounted) {
          toast(
            context,
            'Category not saved to the card: ${errorText(e)}',
            error: true,
          );
        }
      }
    }
    if (!mounted) return;
    // A reviewed bill closes its page; the invoice then opens as for any sale.
    final reviewing = _request != null;
    if (reviewing) {
      navigator.pop();
    } else {
      _reset();
    }
    final under = reviewing ? navigator.context : context;
    if (!under.mounted) return;
    final points = await awardPoints(under, card ?? '', total, id);
    if (!under.mounted) return;
    showInvoice(
      under,
      number: id,
      lines: lines,
      phone: phone,
      date: DateTime.now(),
      cardId: card ?? '',
      points: points,
    );
  }

  Widget _line(BillLine l) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
      child: Row(
        children: [
          NetThumb(l.image, size: 48, icon: Icons.shopping_basket_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                InkWell(
                  onTap: _session.isAdmin ? () => _editPrice(l) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text:
                                '${money(l.price)} × ${l.count} = ${money(l.total)}  ',
                          ),
                          if (_session.isAdmin)
                            const WidgetSpan(
                              child: Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: Brand.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l.count == 1 ? 'Remove' : 'Decrease',
            icon: Icon(
              l.count == 1 ? Icons.delete_outline : Icons.remove_circle_outline,
            ),
            onPressed:
                () =>
                    setState(() => l.count == 1 ? _lines.remove(l) : l.count--),
          ),
          Text(
            '${l.count}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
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
    final theme = Theme.of(context);
    final total = billTotal(_lines);
    final saving = billMrpTotal(_lines) - total;
    _visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    final page = AbsorbPointer(
      absorbing: _saving,
      child: PageBody(
        maxWidth: 760,
        child: Column(
          children: [
            // The camera runs only while this page is the one on screen.
            if (_camera &&
                TickerMode.valuesOf(context).enabled &&
                (ModalRoute.of(context)?.isCurrent ?? true))
              CameraStrip(
                gate: _gate,
                height: MediaQuery.viewInsetsOf(context).bottom > 0 ? 90 : 190,
                onCode: (code) => _lookup(code, typed: false),
              ),
            if (_looking) const LinearProgressIndicator(minHeight: 2),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Column(
                children: [
                  TextField(
                    key: const Key('billing-code'),
                    controller: _code,
                    focusNode: _codeFocus,
                    onSubmitted: _lookup,
                    decoration: const InputDecoration(
                      hintText: 'Scan or type a barcode or club card',
                      isDense: true,
                      prefixIcon: Icon(Icons.qr_code_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: _browse,
                          icon: const Icon(Icons.inventory_2_outlined),
                          label: const Text('Add product'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _custom,
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Custom item'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child:
                  _lines.isEmpty
                      ? const Center(
                        child: Text(
                          'Point the camera at a barcode to add an item',
                        ),
                      )
                      // Newest first, so the item just scanned is in view.
                      : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        itemCount: _lines.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder:
                            (_, i) => _line(_lines[_lines.length - 1 - i]),
                      ),
            ),
            if (_lines.isNotEmpty)
              Material(
                color: theme.colorScheme.surface,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_session.isAdmin)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: DropdownButtonFormField<String>(
                            // Rebuilt after a reset so it shows the cleared value.
                            key: ValueKey(_tier),
                            initialValue: _tier,
                            isDense: true,
                            decoration: const InputDecoration(
                              labelText: 'Customer category',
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
                            onChanged: (v) {
                              setState(() => _tier = v ?? '');
                              _reprice();
                            },
                          ),
                        ),
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        onSubmitted: _phoneScanned,
                        onChanged: (v) {
                          if (RegExp(
                            r'ECM\d{12}',
                            caseSensitive: false,
                          ).hasMatch(v)) {
                            _phoneScanned(v);
                          }
                        },
                        decoration: const InputDecoration(
                          labelText: 'Customer phone (optional)',
                          isDense: true,
                        ),
                      ),
                      if (_card != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: InputChip(
                            avatar: const Icon(
                              Icons.card_membership_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _cardInfo == null
                                  ? 'Points to $_card'
                                  : 'Points to $_card · ${_cardInfo!.tierLabel}'
                                      ' · ${_cardInfo!.available} pts',
                            ),
                            onDeleted:
                                () => setState(() {
                                  _card = null;
                                  _cardInfo = null;
                                }),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  money(total),
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                if (saving > 0)
                                  Text(
                                    'Saves ${money(saving)}',
                                    style: const TextStyle(color: Brand.green),
                                  ),
                              ],
                            ),
                          ),
                          if (_request == null)
                            IconButton(
                              tooltip: 'Clear bill',
                              icon: const Icon(Icons.delete_sweep_outlined),
                              onPressed: () async {
                                if (await confirm(
                                  context,
                                  title: 'Clear this bill?',
                                  message: 'All items will be removed.',
                                  action: 'Clear',
                                  destructive: true,
                                )) {
                                  _reset();
                                }
                              },
                            ),
                          const SizedBox(width: 8),
                          BusyButton(
                            label:
                                _request != null
                                    ? 'Approve & checkout'
                                    : _session.isAdmin
                                    ? 'Checkout'
                                    : 'Send for approval',
                            icon:
                                _session.isAdmin
                                    ? Icons.check_rounded
                                    : Icons.send_rounded,
                            onPressed: _checkout,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (_request == null) return page;
    return Scaffold(
      appBar: AppBar(
        title: Text('Bill from ${_request!.byName}'),
        actions: [
          IconButton(
            tooltip: _camera ? 'Hide scanner' : 'Scan items',
            onPressed: () => setState(() => _camera = !_camera),
            icon: Icon(
              _camera
                  ? Icons.no_photography_outlined
                  : Icons.qr_code_scanner_rounded,
            ),
          ),
          TextButton(
            onPressed: _saving ? null : _reject,
            child: const Text('Reject', style: TextStyle(color: Brand.red)),
          ),
        ],
      ),
      body: SafeArea(child: page),
    );
  }
}
