import 'package:flutter/material.dart';

/// GYYD's warm neutrals and red-orange accent, plus a dark set and one green
/// that always means "coming", "paid" or "done".
class Palette extends ThemeExtension<Palette> {
  final Color bg, card, surface, ink, accent, good, goodBg, badBg, bad;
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
  });

  static const light = Palette(
    bg: Color(0xFFF3F2F2), card: Colors.white, surface: Color(0xFFEAE7E7), ink: Color(0xFF201E1D), accent: Color(0xFFEC3013),
    good: Color(0xFF2F7A60), goodBg: Color(0xFFDCEBE5), badBg: Color(0xFFFFE0D9), bad: Color(0xFF7C1405),
  );
  static const dark = Palette(
    bg: Color(0xFF171615), card: Color(0xFF22201F), surface: Color(0xFF2D2B2B), ink: Color(0xFFF3F2F2), accent: Color(0xFFFF563C),
    good: Color(0xFF7CC9AC), goodBg: Color(0xFF1F3A31), badBg: Color(0xFF4A1A10), bad: Color(0xFFFFB4A5),
  );

  Color get muted => ink.withValues(alpha: 0.66);
  Color get line => ink.withValues(alpha: 0.14);

  @override
  Palette copyWith() => this;
  @override
  Palette lerp(Palette? o, double t) => o == null
      ? this
      : Palette(
          bg: Color.lerp(bg, o.bg, t)!, card: Color.lerp(card, o.card, t)!, surface: Color.lerp(surface, o.surface, t)!,
          ink: Color.lerp(ink, o.ink, t)!, accent: Color.lerp(accent, o.accent, t)!, good: Color.lerp(good, o.good, t)!,
          goodBg: Color.lerp(goodBg, o.goodBg, t)!, badBg: Color.lerp(badBg, o.badBg, t)!, bad: Color.lerp(bad, o.bad, t)!,
        );
}

const cream = Color(0xFFF3F2F2);
const night = Color(0xFF171615);

/// Red that keeps white button text readable.
const accentFill = Color(0xFFD92A0F);

extension PaletteX on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
}

TextStyle type(double size, int weight, Color color, {double? height, double spacing = 0}) => TextStyle(
  fontFamily: 'Archivo',
  fontSize: size,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  fontVariations: [FontVariation('wght', weight.toDouble())],
  color: color,
  height: height,
  letterSpacing: spacing,
  wordSpacing: weight >= 800 ? size * 0.07 : 0,
);

class T {
  static TextStyle display(Color c, {double size = 50}) => type(size, 900, c, height: 0.98, spacing: -size * 0.035);
  static TextStyle h1(Color c, {double size = 30}) => type(size, 900, c, height: 1.05, spacing: -size * 0.03);
  static TextStyle h2(Color c, {double size = 22}) => type(size, 900, c, height: 1.1, spacing: -size * 0.025);
  static TextStyle title(Color c, {double size = 15}) => type(size, 800, c, height: 1.25, spacing: -0.2);
  static TextStyle body(Color c, {double size = 14}) => type(size, 500, c, height: 1.45);
  static TextStyle label(Color c, {double size = 11}) => type(size, 700, c, height: 1.2, spacing: 0.1);
}

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.light ? Palette.light : Palette.dark;
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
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
      enabledBorder: border(p.line),
      focusedBorder: border(p.accent, 1.6),
      errorBorder: border(p.accent),
      focusedErrorBorder: border(p.accent, 1.6),
    ),
  );
}
