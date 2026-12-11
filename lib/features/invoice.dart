import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/widgets.dart';
import '../data/bill_links.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'pdf_text.dart';

Future<Uint8List> buildInvoicePdf({
  required String storeName,
  required String storeAddress,
  required String number,
  required DateTime? date,
  required String phone,
  required List<BillLine> lines,
  String cardId = '',
  int points = 0,
  List<String> fonts = const [],
}) async {
  // The built-in PDF font has no rupee glyph.
  String rs(num v) => 'Rs. ${v.toStringAsFixed(2)}';
  final doc = pw.Document();
  final total = billTotal(lines);
  final mrp = billMrpTotal(lines);
  final title =
      await pdfText(storeName, size: 20, bold: true, maxWidth: 480, fonts: fonts);
  final address = await pdfText(storeAddress, fonts: fonts);
  final items = [
    for (final l in lines) await pdfText(l.name, maxWidth: 200, fonts: fonts)
  ];
  pw.Widget row(String label, String value, {bool bold = false}) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          for (final t in [label, value])
            pw.Text(t,
                style: bold
                    ? pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)
                    : null),
        ],
      );
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    build: (_) => [
      title,
      address,
      pw.SizedBox(height: 18),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('INVOICE', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text('No: $number'),
          pw.Text('Date: ${dateTime(date)}'),
          if (phone.isNotEmpty) pw.Text('Customer: $phone'),
          if (cardId.isNotEmpty) pw.Text('Club card: $cardId'),
        ]),
        pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: number, width: 56, height: 56),
      ]),
      pw.SizedBox(height: 18),
      pw.TableHelper.fromTextArray(
        headers: ['Item', 'Qty', 'MRP', 'Price', 'Amount'],
        data: [
          for (final (i, l) in lines.indexed)
            [items[i], '${l.count}', rs(l.mrp), rs(l.price), rs(l.total)]
        ],
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
        columnWidths: {0: const pw.FlexColumnWidth(3)},
        cellAlignments: {
          for (var i = 1; i < 5; i++) i: pw.Alignment.centerRight,
        },
      ),
      pw.SizedBox(height: 12),
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.SizedBox(
          width: 220,
          child: pw.Column(children: [
            row('MRP total', rs(mrp)),
            row('You saved', rs(mrp - total)),
            pw.Divider(),
            row('Total', rs(total), bold: true),
            if (cardId.isNotEmpty && points > 0)
              row('Club points earned', '$points'),
          ]),
        ),
      ),
      pw.SizedBox(height: 30),
      pw.Center(child: pw.Text('Thank you for shopping with us!')),
    ],
  ));
  return doc.save();
}

Future<void> showInvoice(
  BuildContext context, {
  required String number,
  required List<BillLine> lines,
  required String phone,
  required DateTime? date,
  String cardId = '',
  int points = 0,
}) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => _InvoicePage(
            number: number,
            lines: lines,
            phone: phone,
            date: date,
            cardId: cardId,
            points: points),
      ),
    );

class _InvoicePage extends StatefulWidget {
  const _InvoicePage(
      {required this.number,
      required this.lines,
      required this.phone,
      required this.date,
      this.cardId = '',
      this.points = 0});
  final String number;
  final List<BillLine> lines;
  final String phone;
  final DateTime? date;
  final String cardId;
  final int points;

  @override
  State<_InvoicePage> createState() => _InvoicePageState();
}

class _InvoicePageState extends State<_InvoicePage> {
  late final Future<Uint8List> _pdf = _build();

  Future<Uint8List> _build() async {
    final store = await StoreRepo.load();
    // Loaded before drawing so Hindi never renders as empty boxes, notably on
    // web. Offline, the device's own fonts are used.
    var fonts = const <String>[];
    try {
      final hindi = GoogleFonts.notoSansDevanagari();
      await GoogleFonts.pendingFonts([hindi]);
      fonts = [hindi.fontFamily!];
    } catch (e) {
      debugPrint('Hindi font unavailable: $e');
    }
    return buildInvoicePdf(
      storeName: store.name,
      storeAddress: store.address,
      number: widget.number,
      date: widget.date,
      phone: widget.phone,
      lines: widget.lines,
      cardId: widget.cardId,
      points: widget.points,
      fonts: fonts,
    );
  }

  String? _link;

  Future<void> _share() async {
    var phone = widget.phone;
    if (phoneKey(phone).length != 10) {
      phone = await askText(context,
              title: 'Send bill',
              label: '10-digit phone number',
              keyboard: TextInputType.phone,
              action: 'Next') ??
          '';
      if (phone.isEmpty) return;
      if (phoneKey(phone).length != 10) throw Exception('Enter a 10-digit number.');
    }
    final link = _link ??= await BillLinks.create(widget.number, await _pdf);
    if (!mounted) return;
    final number = '91${phoneKey(phone)}';
    final text = Uri.encodeComponent(
        'Thank you for shopping with us! Your bill of ${money(billTotal(widget.lines))}: $link');
    // iOS separates the SMS body with "&", everything else with "?".
    final separator = defaultTargetPlatform == TargetPlatform.iOS ? '&' : '?';
    // Opening another app straight from a tap keeps browsers from blocking it.
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (icon, label, url) in [
            (Icons.sms_outlined, 'Send by SMS', 'sms:+$number${separator}body=$text'),
            (Icons.chat_outlined, 'Send on WhatsApp', 'https://wa.me/$number?text=$text'),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () async {
                Navigator.pop(sheet);
                final ok = await launchUrl(Uri.parse(url),
                    mode: LaunchMode.externalApplication);
                if (!ok && mounted) toast(context, 'Could not open it', error: true);
              },
            ),
          ListTile(
            leading: const Icon(Icons.link_rounded),
            title: const Text('Copy link'),
            subtitle: Text(link),
            onTap: () {
              Clipboard.setData(ClipboardData(text: link));
              Navigator.pop(sheet);
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Invoice')),
        body: PdfPreview(
          build: (_) => _pdf,
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          pdfFileName: 'invoice-${widget.number}.pdf',
          loadingWidget: const CircularProgressIndicator(),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: BusyButton(
                label: 'Send bill to customer',
                icon: Icons.send_rounded,
                expand: true,
                onPressed: _share),
          ),
        ),
      );
}
