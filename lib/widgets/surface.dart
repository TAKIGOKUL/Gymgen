import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A fine film grain, made once on the phone and tiled over the background
/// so flat colour reads as a matte surface with some depth.
class Grain {
  static final image = ValueNotifier<ui.Image?>(null);
  static bool _started = false;

  static void warm() {
    if (_started) return;
    _started = true;
    const n = 192;
    final r = Random(7);
    final px = Uint8List(n * n * 4);
    for (var i = 0; i < n * n; i++) {
      // A soft spread either side of nothing: some dots a touch lighter,
      // some a touch darker, so it neither lightens nor darkens the page on
      // average. Baked as white or black dots with their own transparency,
      // so drawing it is a plain blend: no reading back the screen, which
      // an overlay blend needs on every frame and which made swipes stutter.
      final d = ((r.nextDouble() + r.nextDouble() + r.nextDouble() - 1.5) * 120 / 128).clamp(-1.0, 1.0);
      final v = d > 0 ? 255 : 0;
      px[i * 4] = v;
      px[i * 4 + 1] = v;
      px[i * 4 + 2] = v;
      px[i * 4 + 3] = (d.abs() * 255).round();
    }
    ui.decodeImageFromPixels(px, n, n, ui.PixelFormat.rgba8888, (img) => image.value = img);
  }
}

/// Paints the grain behind whatever it wraps.
class GrainPainter extends CustomPainter {
  final bool dark;
  final double ratio;
  GrainPainter({required this.dark, required this.ratio}) : super(repaint: Grain.image);

  @override
  void paint(Canvas canvas, Size size) {
    final img = Grain.image.value;
    if (img == null) return;
    // One grain dot is about two physical pixels: fine, but still felt.
    final s = 2 / ratio;
    final m = Float64List(16)
      ..[0] = s
      ..[5] = s
      ..[10] = 1
      ..[15] = 1;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ImageShader(img, TileMode.repeated, TileMode.repeated, m, filterQuality: FilterQuality.none)
        ..color = Color.fromRGBO(0, 0, 0, dark ? 0.09 : 0.06),
    );
  }

  @override
  bool shouldRepaint(GrainPainter old) => old.dark != dark || old.ratio != ratio;
}

/// Scales the whole app like a phone's display zoom. Layout happens in a
/// smaller or larger logical screen that is then fitted to the real one, so
/// spacing, touch areas and text all grow or shrink together.
class AppZoom extends StatelessWidget {
  final double zoom;
  final Widget child;
  const AppZoom({super.key, required this.zoom, required this.child});

  @override
  Widget build(BuildContext context) {
    if (zoom == 1.0) return child;
    final mq = MediaQuery.of(context);
    final size = mq.size / zoom;
    return MediaQuery(
      data: mq.copyWith(
        size: size,
        devicePixelRatio: mq.devicePixelRatio * zoom,
        padding: mq.padding / zoom,
        viewPadding: mq.viewPadding / zoom,
        viewInsets: mq.viewInsets / zoom,
        systemGestureInsets: mq.systemGestureInsets / zoom,
      ),
      child: FittedBox(
        fit: BoxFit.fill,
        alignment: Alignment.topLeft,
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    );
  }
}
