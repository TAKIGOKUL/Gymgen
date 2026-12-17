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
      // Mostly mid grey, with a soft spread either side, so it neither
      // lightens nor darkens the page on average.
      final v = (128 + (r.nextDouble() + r.nextDouble() + r.nextDouble() - 1.5) * 120).clamp(0, 255).toInt();
      px[i * 4] = v;
      px[i * 4 + 1] = v;
      px[i * 4 + 2] = v;
      px[i * 4 + 3] = 255;
    }
    ui.decodeImageFromPixels(px, n, n, ui.PixelFormat.rgba8888, (img) => image.value = img);
  }
}

/// The page background: a soft green glow from the top right and the matte
/// grain blended over it. Both never change for a given screen and theme,
/// so the whole thing is drawn once into a picture and reused. Each frame
/// then just places that picture, which keeps swipes smooth while the
/// surface looks exactly as before.
class Backdrop {
  static final _baked = <String, ui.Image>{};

  static ui.Image? of({required Size screen, required double ratio, required Color bg, required Color glow, required bool dark, required bool grain}) {
    final noise = Grain.image.value;
    if (grain && noise == null) return null;
    final key = '${screen.width.round()}x${screen.height.round()}@$ratio ${bg.toARGB32()} ${glow.toARGB32()} $dark $grain';
    final hit = _baked[key];
    if (hit != null) return hit;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)..scale(ratio);
    final rect = Offset.zero & screen;
    canvas.drawRect(rect, Paint()..color = bg);
    canvas.drawRect(rect, Paint()..shader = RadialGradient(center: dark ? const Alignment(0.9, -1.1) : const Alignment(-1.1, 1.1), radius: dark ? 1.75 : 1.2, colors: [glow, bg]).createShader(rect));
    if (dark) {
      // Dark page: a second, softer green glow from the bottom left, so the
      // page reads green rather than near black.
      final moss = Color.alphaBlend(const Color(0xFF2E7D22).withValues(alpha: 0.32), bg);
      canvas.drawRect(
        rect,
        Paint()..shader = RadialGradient(center: const Alignment(-1.2, 1.15), radius: 1.3, colors: [moss, moss.withValues(alpha: 0)]).createShader(rect),
      );
    }
    if (!dark) {
      // A second, cooler glow from the bottom left, so the light page has depth too.
      final mint = Color.alphaBlend(const Color(0xFF2E7D5B).withValues(alpha: 0.22), bg);
      canvas.drawRect(
        rect,
        Paint()..shader = RadialGradient(center: const Alignment(0.9, -1.1), radius: 1.0, colors: [mint, mint.withValues(alpha: 0)]).createShader(rect),
      );
    }
    if (grain) {
      // One grain dot is about two physical pixels: fine, but still felt.
      final k = 2 / ratio;
      final m = Float64List(16)
        ..[0] = k
        ..[5] = k
        ..[10] = 1
        ..[15] = 1;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ImageShader(noise!, TileMode.repeated, TileMode.repeated, m, filterQuality: FilterQuality.none)
          ..blendMode = BlendMode.overlay
          ..color = Color.fromRGBO(0, 0, 0, dark ? 0.16 : 0.11),
      );
    }
    final img = rec.endRecording().toImageSync((screen.width * ratio).ceil(), (screen.height * ratio).ceil());
    // Only a few variants ever exist (light, dark, a rotation); let GC collect evicted ones
    // so Impeller never loses an in-flight frame texture during transitions or IME resizes.
    if (_baked.length >= 8) _baked.remove(_baked.keys.first);
    return _baked[key] = img;
  }
}

/// Draws the baked background, lined up with the screen, behind a page.
class BackdropPainter extends CustomPainter {
  final Size screen;
  final double ratio;
  final Color bg, glow;
  final bool dark, grain;
  BackdropPainter({required this.screen, required this.ratio, required this.bg, required this.glow, required this.dark, required this.grain})
    : super(repaint: Grain.image);

  @override
  void paint(Canvas canvas, Size size) {
    final img = Backdrop.of(screen: screen, ratio: ratio, bg: bg, glow: glow, dark: dark, grain: grain);
    if (img == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = bg);
      return;
    }
    final w = (size.width * ratio).clamp(0.0, img.width.toDouble()), h = (size.height * ratio).clamp(0.0, img.height.toDouble());
    canvas.drawImageRect(img, Rect.fromLTWH(0, 0, w, h), Rect.fromLTWH(0, 0, w / ratio, h / ratio), Paint());
    if (size.height * ratio > h) canvas.drawRect(Rect.fromLTRB(0, h / ratio, size.width, size.height), Paint()..color = bg);
  }

  @override
  bool shouldRepaint(BackdropPainter old) =>
      old.screen != screen || old.ratio != ratio || old.bg != bg || old.glow != glow || old.dark != dark || old.grain != grain;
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
