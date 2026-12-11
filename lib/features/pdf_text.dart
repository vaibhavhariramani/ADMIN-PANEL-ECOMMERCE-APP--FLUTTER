import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:pdf/widgets.dart' as pw;

/// Text for a PDF. The pdf package has no Hindi font and cannot shape
/// Devanagari (vowel signs land in the wrong place), so anything beyond
/// Latin-1 is drawn by Flutter's text engine and embedded as an image.
Future<pw.Widget> pdfText(
  String text, {
  double size = 12,
  bool bold = false,
  double maxWidth = 480,
  List<String> fonts = const [],
}) async {
  if (text.runes.every((r) => r < 256)) {
    return pw.Text(text,
        style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : null));
  }
  const scale = 4.0;
  final painter = TextPainter(
    textDirection: ui.TextDirection.ltr,
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: const Color(0xFF000000),
        fontSize: size,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        fontFamily: fonts.isEmpty ? null : fonts.first,
        fontFamilyFallback: fonts,
      ),
    ),
  )..layout(maxWidth: maxWidth);
  final width = painter.width.ceilToDouble();
  final height = painter.height.ceilToDouble();
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder)..scale(scale), Offset.zero);
  final picture = recorder.endRecording();
  final image = await picture.toImage((width * scale).toInt(), (height * scale).toInt());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  painter.dispose();
  return pw.Image(pw.MemoryImage(png!.buffer.asUint8List()), width: width, height: height);
}
