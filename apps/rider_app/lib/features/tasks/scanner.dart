import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

/// Builds the camera view that reports a scanned code.
typedef ScannerBuilder = Widget Function(ValueChanged<String> onCode);

/// Tests replace this: there is no camera on a test machine.
final scannerProvider = Provider<ScannerBuilder>(
  (ref) =>
      (onCode) => _CameraScanner(onCode),
);

class _CameraScanner extends StatefulWidget {
  const _CameraScanner(this.onCode);

  final ValueChanged<String> onCode;

  @override
  State<_CameraScanner> createState() => _CameraScannerState();
}

class _CameraScannerState extends State<_CameraScanner> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  String? _last;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(SlRadius.large),
    child: SizedBox(
      height: 280,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              final code = capture.barcodes.firstOrNull?.rawValue;
              // The same label stays in view; report it once.
              if (code == null || code == _last) return;
              _last = code;
              widget.onCode(code);
            },
            errorBuilder: (context, _) => const ColoredBox(
              color: SlColors.ivory,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(SlSpace.md),
                  child: Text(
                    'The camera is not available. Allow camera access or type the code.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: SlSpace.xs,
            bottom: SlSpace.xs,
            child: IconButton.filled(
              tooltip: 'Flash',
              onPressed: _controller.toggleTorch,
              icon: const SlGlyph(Icons.flash_on),
            ),
          ),
        ],
      ),
    ),
  );
}
