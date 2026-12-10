import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Light ground from the first GymGen design, greens from the Night design.
/// Red now only ever means a problem; amber means streak or due soon.
class Palette extends ThemeExtension<Palette> {
  final Color bg, card, surface, ink, accent, good, goodBg, badBg, bad, warm, warmBg;
  const Palette({
    required this.bg,
    required this.card,
    required this.surface,
    required this.ink,
    required this.accent,
    required this.good,
    required this.goodBg,
    required this.badBg,
    required this.bad,
    required this.warm,
    required this.warmBg,
  });

  static const light = Palette(
    bg: Color(0xFFF4F6F1), card: Colors.white, surface: Color(0xFFE6ECE1), ink: Color(0xFF12251A), accent: Color(0xFF1C7012),
    good: Color(0xFF1C7012), goodBg: Color(0xFFDDF3D5), badBg: Color(0xFFFFE3DD), bad: Color(0xFFA8200D), warm: Color(0xFF85500A), warmBg: Color(0xFFFFEED2),
  );
  static const dark = Palette(
    bg: Color(0xFF08130B), card: Color(0xFF12251A), surface: Color(0xFF1C3526), ink: Color(0xFFEEF6EA), accent: Color(0xFFA8F29A),
    good: Color(0xFFA8F29A), goodBg: Color(0xFF16401A), badBg: Color(0xFF4A1D15), bad: Color(0xFFFFA996), warm: Color(0xFFFFC15A), warmBg: Color(0xFF3A2C12),
  );

  Color get muted => ink.withValues(alpha: 0.66);
  Color get line => ink.withValues(alpha: 0.14);

  /// Borders that must be seen (inputs, outlined buttons): about 3:1.
  Color get outline => ink.withValues(alpha: 0.38);

  @override
  Palette copyWith() => this;
  @override
  Palette lerp(Palette? o, double t) => o == null
      ? this
      : Palette(
          bg: Color.lerp(bg, o.bg, t)!, card: Color.lerp(card, o.card, t)!, surface: Color.lerp(surface, o.surface, t)!,
          ink: Color.lerp(ink, o.ink, t)!, accent: Color.lerp(accent, o.accent, t)!, good: Color.lerp(good, o.good, t)!,
          goodBg: Color.lerp(goodBg, o.goodBg, t)!, badBg: Color.lerp(badBg, o.badBg, t)!, bad: Color.lerp(bad, o.bad, t)!,
          warm: Color.lerp(warm, o.warm, t)!, warmBg: Color.lerp(warmBg, o.warmBg, t)!,
        );
}

const cream = Color(0xFFEEF6EA);
const night = Color(0xFF08130B);
const lime = Color(0xFF66FF44);
const ember = Color(0xFFFFC15A);

/// Text on lime.
const onLime = Color(0xFF062A09);

/// Green that keeps white text readable.
const accentFill = Color(0xFF1F7A14);

const limeGradient = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7BFF5C), Color(0xFF55E836)]);
const fieldGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1F7A14), Color(0xFF105008), Color(0xFF0B2A0F)], stops: [0, 0.55, 1]);

extension PaletteX on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
}

TextStyle type(double size, int weight, Color color, {double? height, double spacing = 0, double width = 100}) => TextStyle(
  fontFamily: 'Archivo',
  fontSize: size,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  fontVariations: [FontVariation('wght', weight.toDouble()), FontVariation('wdth', width)],
  color: color,
  height: height,
  letterSpacing: spacing,
  wordSpacing: weight >= 800 ? size * 0.07 : 0,
);

class T {
  static TextStyle display(Color c, {double size = 50}) => type(size, 900, c, height: 0.98, spacing: -size * 0.035);
  /// Wide numerals for the one big number on a screen.
  static TextStyle number(Color c, {double size = 84}) => type(size, 900, c, height: 0.98, spacing: -size * 0.04, width: 118);

  /// Script lettering, like the name on a team jersey. Names and wins only.
  static TextStyle script(Color c, {double size = 36}) => TextStyle(fontFamily: 'Yellowtail', fontSize: size, color: c, height: 1.15);
  static TextStyle h1(Color c, {double size = 30}) => type(size, 900, c, height: 1.05, spacing: -size * 0.03);
  static TextStyle h2(Color c, {double size = 22}) => type(size, 900, c, height: 1.1, spacing: -size * 0.025);
  static TextStyle title(Color c, {double size = 15}) => type(size, 800, c, height: 1.25, spacing: -0.2);
  static TextStyle body(Color c, {double size = 14}) => type(size, 500, c, height: 1.45);
  static TextStyle label(Color c, {double size = 11}) => type(size, 700, c, height: 1.2, spacing: 0.1);
}

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.light ? Palette.light : Palette.dark;
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(R.m), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    fontFamily: 'Archivo',
    scaffoldBackgroundColor: p.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: p.accent, brightness: b, primary: p.accent, surface: p.bg, onSurface: p.ink),
    extensions: [p],
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      errorMaxLines: 3,
      hintStyle: T.body(p.muted),
      labelStyle: T.body(p.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      enabledBorder: border(p.outline),
      focusedBorder: border(p.accent, 1.6),
      errorBorder: border(p.bad),
      focusedErrorBorder: border(p.bad, 1.6),
    ),
  );
}


/// Spacing, from docs/DESIGN_LANGUAGE.md. Everything sits on these.
abstract final class S {
  static const edge = 20.0, gutter = 12.0, section = 32.0, card = 16.0, hero = 20.0;
}

/// Corner radii. Cards 24, sheets and the tab bar 28, controls 16, icon tiles 12.
abstract final class R {
  static const xs = 4.0, s = 8.0, m = 12.0, l = 16.0, xl = 24.0, xxl = 28.0, full = 999.0;
}

/// Motion. Toggles 150, cards and sizes 220, fills 300.
abstract final class M {
  static const quick = Duration(milliseconds: 150), base = Duration(milliseconds: 220), slow = Duration(milliseconds: 300);
}

/// A rounded box with continuous corners, the way iOS draws them: the curve
/// eases into the straight edge instead of meeting it at a hard point. Takes
/// the same arguments as [BoxDecoration].
Decoration sq({Color? color, Gradient? gradient, List<BoxShadow>? boxShadow, BoxBorder? border, required BorderRadius borderRadius, DecorationImage? image}) =>
    SqDecoration(color: color, gradient: gradient, shadows: boxShadow, side: border is Border ? border.top : BorderSide.none, radius: borderRadius, image: image);

class SqDecoration extends Decoration {
  final Color? color;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;
  final BorderSide side;
  final BorderRadius radius;
  final DecorationImage? image;
  const SqDecoration({this.color, this.gradient, this.shadows, this.side = BorderSide.none, required this.radius, this.image});

  ShapeDecoration get _fill => ShapeDecoration(color: color, gradient: gradient, image: image, shape: RoundedSuperellipseBorder(borderRadius: radius, side: side));

  @override
  bool get isComplex => true;

  @override
  Path getClipPath(Rect rect, TextDirection textDirection) => _fill.getClipPath(rect, textDirection);

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) => _fill.hitTest(size, position, textDirection: textDirection);

  @override
  SqDecoration? lerpFrom(Decoration? a, double t) => a is SqDecoration ? _lerp(a, this, t) : null;

  @override
  SqDecoration? lerpTo(Decoration? b, double t) => b is SqDecoration ? _lerp(this, b, t) : null;

  static SqDecoration _lerp(SqDecoration a, SqDecoration b, double t) => SqDecoration(
    color: Color.lerp(a.color, b.color, t),
    gradient: Gradient.lerp(a.gradient, b.gradient, t),
    shadows: BoxShadow.lerpList(a.shadows, b.shadows, t),
    side: BorderSide.lerp(a.side, b.side, t),
    radius: BorderRadius.lerp(a.radius, b.radius, t)!,
    image: t < 0.5 ? a.image : b.image,
  );

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _SqPainter(this, onChanged);

  @override
  bool operator ==(Object other) =>
      other is SqDecoration && other.color == color && other.gradient == gradient && listEquals(other.shadows, shadows) && other.side == side && other.radius == radius && other.image == image;

  @override
  int get hashCode => Object.hash(color, gradient, Object.hashAll(shadows ?? const []), side, radius, image);
}

class _SqPainter extends BoxPainter {
  final SqDecoration d;
  final BoxPainter fill;
  _SqPainter(this.d, VoidCallback? onChanged) : fill = d._fill.createBoxPainter(onChanged), super(onChanged);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final rect = offset & configuration.size!;
    // Soft shadows come from a plain rounded rectangle: once blurred it looks
    // the same, and every renderer blurs it reliably.
    for (final s in d.shadows ?? const <BoxShadow>[]) {
      canvas.drawRRect(d.radius.toRRect(rect.shift(s.offset).inflate(s.spreadRadius)), s.toPaint());
    }
    fill.paint(canvas, offset, configuration);
  }

  @override
  void dispose() {
    fill.dispose();
    super.dispose();
  }
}

/// Continuous-corner shape for buttons, sheets and ink.
RoundedSuperellipseBorder squircle(double r, {BorderSide side = BorderSide.none}) => RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r), side: side);
