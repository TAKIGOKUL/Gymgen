/// Picture cards for rich notifications, drawn on the phone.
///
/// Swiggy, Flipkart and Blinkit attach a big image under the text
/// (Android's BigPictureStyle). Theirs are server-made banners; ours are
/// drawn here from the member's own numbers: a streak, a badge, the day's
/// check-ins. A 1024×512 PNG in the cache folder, reused while unchanged.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import '../theme/app_theme.dart' show G;

class NotifyArt {
  /// What the card shows: a big [emoji], a big [number] and a short [caption].
  final String emoji, number, caption, gym;
  const NotifyArt(this.emoji, this.number, this.caption, {this.gym = ''});

  String get _name => 'n_${Object.hash(emoji, number, caption, gym).toUnsigned(32)}.png';

  /// Draws the card (or reuses it) and returns its file path, or null if drawing fails.
  Future<String?> file() async {
    try {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/notify/$_name');
      if (f.existsSync()) return f.path;
      await f.parent.create(recursive: true);
      await f.writeAsBytes(await png());
      return f.path;
    } catch (_) {
      return null;
    }
  }

  static const w = 1024.0, h = 512.0;

  Future<List<int>> png() async {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
    final bg = Paint()
      ..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(w, h), [const Color(0xFF0B1F0C), G.primary]);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, w, h), const Radius.circular(48)), bg);
    // Soft glow behind the emoji.
    c.drawCircle(const Offset(w - 230, h / 2), 210, Paint()..color = const Color(0x33FFFFFF));
    _text(c, emoji, 220, const Offset(w - 230, h / 2), center: true);
    _text(c, number, number.length > 4 ? 150 : 210, const Offset(64, 70), weight: FontWeight.w800);
    _text(c, caption, 54, const Offset(68, 330), maxWidth: w - 520, weight: FontWeight.w600, alpha: 0.92, lines: 1);
    if (gym.isNotEmpty) _text(c, gym.toUpperCase(), 32, const Offset(68, 430), alpha: 0.6, spacing: 4);
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  static void _text(Canvas c, String s, double size, Offset at,
      {bool center = false, double maxWidth = w, FontWeight weight = FontWeight.w500, double alpha = 1, double spacing = 0, int lines = 2}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: Color.fromRGBO(255, 255, 255, alpha), fontSize: size, fontWeight: weight, letterSpacing: spacing, height: 1.05),
      ),
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    tp.paint(c, center ? at - Offset(tp.width / 2, tp.height / 2) : at);
  }
}
