import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme/app_theme.dart';

/// The one QR viewfinder used everywhere: joining a gym and daily check-in.
/// Always centred, a green frame with corner marks and a sweeping line.
class ScanFrame extends StatefulWidget {
  final ValueChanged<String> onCode;
  final String cameraOff;
  final bool paused;
  final MobileScannerController? controller;
  final Widget? fallbackAction;
  final VoidCallback? onTorch;
  final bool torchOn;
  final VoidCallback? onManualCode;
  final String manualLabel;
  const ScanFrame({
    super.key,
    required this.onCode,
    this.cameraOff = 'Camera is off. Allow it in settings.',
    this.paused = false,
    this.controller,
    this.fallbackAction,
    this.onTorch,
    this.torchOn = false,
    this.onManualCode,
    this.manualLabel = 'Enter 6-digit desk code',
  });

  /// 25% larger than the old 260 point box, but never wider than the screen.
  static const size = 325.0;

  @override
  State<ScanFrame> createState() => _ScanFrameState();
}

class _ScanFrameState extends State<ScanFrame> with SingleTickerProviderStateMixin {
  static final _inTest = Platform.environment.containsKey('FLUTTER_TEST');
  late final _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));

  @override
  void initState() {
    super.initState();
    if (!widget.paused) _sweep.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(ScanFrame old) {
    super.didUpdateWidget(old);
    if (widget.paused) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final good = Palette.dark.good;
    return Center(
      child: LayoutBuilder(
        builder: (context, box) {
          final side = box.maxWidth.isFinite ? box.maxWidth.clamp(200.0, ScanFrame.size) : ScanFrame.size;
          return SizedBox.square(
            dimension: side,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: ClipRSuperellipse(
                    borderRadius: BorderRadius.circular(R.xxl),
                    child: ColoredBox(
                      color: Colors.black,
                      child: _inTest
                          ? Center(
                              child: Icon(Icons.qr_code_2_rounded, size: side * 0.5, color: cream.withValues(alpha: 0.16)),
                            )
                          : MobileScanner(
                              controller: widget.controller,
                              onDetect: (capture) {
                                if (widget.paused) return;
                                for (final b in capture.barcodes) {
                                  if (b.rawValue != null) widget.onCode(b.rawValue!);
                                }
                              },
                              errorBuilder: (_, _) => Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(widget.cameraOff, textAlign: TextAlign.center, style: T.body(cream)),
                                      if (widget.fallbackAction != null) ...[const SizedBox(height: 14), widget.fallbackAction!],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _sweep,
                    builder: (_, _) => CustomPaint(painter: _FramePainter(good, _sweep.value)),
                  ),
                ),
                if (widget.onTorch != null || widget.onManualCode != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.onTorch != null)
                          IconButton(
                            tooltip: widget.torchOn ? 'Turn off flashlight' : 'Turn on flashlight',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black.withValues(alpha: 0.65),
                              fixedSize: const Size(48, 48),
                            ),
                            onPressed: widget.onTorch,
                            icon: Icon(
                              widget.torchOn ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
                              color: widget.torchOn ? good : cream,
                              size: 22,
                            ),
                          ),
                        if (widget.onTorch != null && widget.onManualCode != null) const SizedBox(width: 8),
                        if (widget.onManualCode != null)
                          Flexible(
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                backgroundColor: Colors.black.withValues(alpha: 0.65),
                                foregroundColor: cream,
                                minimumSize: const Size(48, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.full)),
                              ),
                              onPressed: widget.onManualCode,
                              icon: const Icon(Icons.dialpad_rounded, size: 16),
                              label: Text(widget.manualLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(cream, size: 12)),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  final Color color;
  final double t;
  _FramePainter(this.color, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(1.5, 1.5, size.width - 3, size.height - 3);
    final shape = RSuperellipse.fromRectAndRadius(r, const Radius.circular(R.xxl + 3));
    // Thin green frame all round.
    canvas.drawRSuperellipse(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
    // Bold corner marks so the eye lands on the middle.
    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = color;
    const k = 34.0, i = 18.0;
    final w = size.width, h = size.height;
    for (final (x, y, dx, dy) in [(i, i, 1.0, 1.0), (w - i, i, -1.0, 1.0), (i, h - i, 1.0, -1.0), (w - i, h - i, -1.0, -1.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + dy * k)
          ..lineTo(x, y)
          ..lineTo(x + dx * k, y),
        mark,
      );
    }
    // The sweeping line with a soft glow trailing it.
    final y = h * 0.14 + h * 0.72 * Curves.easeInOut.transform(t);
    final line = Rect.fromLTWH(w * 0.12, y - 1.5, w * 0.76, 3);
    canvas.drawRect(
      Rect.fromLTWH(line.left, y - 26, line.width, 26),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.22)],
        ).createShader(Rect.fromLTWH(line.left, y - 26, line.width, 26)),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(line, const Radius.circular(2)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.t != t || old.color != color;
}
