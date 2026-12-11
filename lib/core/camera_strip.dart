import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scan_gate.dart';
import 'theme.dart';

/// A live scanner that sits inside a page and reports each barcode once.
class CameraStrip extends StatefulWidget {
  const CameraStrip(
      {super.key, required this.gate, required this.onCode, required this.height});

  /// Owned by the page, so reopening the camera doesn't re-count a barcode
  /// that is still in view.
  final ScanGate gate;
  final ValueChanged<String> onCode;
  final double height;

  @override
  State<CameraStrip> createState() => _CameraStripState();
}

class _CameraStripState extends State<CameraStrip> {
  final _camera = MobileScannerController();

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        height: widget.height,
        width: double.infinity,
        color: Colors.black,
        child: Stack(fit: StackFit.expand, children: [
          MobileScanner(
            controller: _camera,
            onDetect: (capture) {
              final code = capture.barcodes.firstOrNull?.rawValue;
              if (code == null || !widget.gate.accept(code, DateTime.now())) return;
              HapticFeedback.mediumImpact();
              widget.onCode(code);
            },
            errorBuilder: (context, error) => const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Camera unavailable. Allow camera access in Settings, or type the barcode below.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Center(
              child: FractionallySizedBox(
                widthFactor: 0.72,
                heightFactor: 0.62,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(child: Divider(color: Brand.red, thickness: 2)),
                ),
              ),
            ),
          ),
          Positioned(
            right: 4,
            bottom: 4,
            child: IconButton(
              tooltip: 'Torch',
              color: Colors.white,
              icon: const Icon(Icons.flashlight_on_outlined),
              onPressed: _camera.toggleTorch,
            ),
          ),
        ]),
      );
}
