import 'package:flutter/widgets.dart';

/// Colours from the Figma collection "AgriNex · Color".
class C {
  C._();
  static const forest = Color(0xFF16402A);
  static const ink = forest;
  static const teal = Color(0xFF12808F);
  static const lime = Color(0xFFB4F03C);
  static const mid = Color(0xFF0E8F63);
  static const bg = Color(0xFFF6FAF4);
  static const white = Color(0xFFFFFFFF);
  static const tint = Color(0xFFE3EFDD);
  static const softTile = Color(0xFFE8F1E4);
  static const line = Color(0xFFDDE7DA);
  static const fieldLine = Color(0xFFC9D6C5);
  static const ink2 = Color(0xFF5F6B63);
  static const warn = Color(0xFFF2A93B);
  static const danger = Color(0xFFD9534F);
  static const chevron = Color(0xFFA3ADA6);
  static const dark = Color(0xFF0F1A13);

  static const goodBg = Color(0xFFE1F3EA), goodFg = Color(0xFF0A6544);
  static const warnBg = Color(0xFFFDF1DC), warnFg = Color(0xFF7A4F08);
  static const dangerBg = Color(0xFFFBE7E6), dangerFg = Color(0xFFA3302C);
  static const infoBg = Color(0xFFE0F0F2), infoFg = Color(0xFF0C5A65);
  static const neutralBg = Color(0xFFEDF1EC), neutralFg = Color(0xFF46524A);
  static const infoNote = Color(0xFFE6F2F3);
  static const search = Color(0xFFE8EDE6);
}

/// Text styles. Inter everywhere, sizes from the Figma type scale.
class T {
  T._();
  static TextStyle _s(double size, double line, FontWeight w, [double em = 0]) => TextStyle(
        fontFamily: 'packages/agrinex_ui/Inter',
        fontSize: size,
        height: line / size,
        fontWeight: w,
        fontVariations: [FontVariation('wght', w.value.toDouble())],
        letterSpacing: em * size,
        color: C.ink,
        decoration: TextDecoration.none,
        leadingDistribution: TextLeadingDistribution.even,
      );
  static final large = _s(34, 41, FontWeight.w700, -.022);
  static final title1 = _s(28, 34, FontWeight.w700, -.02);
  static final title2 = _s(22, 28, FontWeight.w700, -.017);
  static final title3 = _s(20, 25, FontWeight.w600, -.015);
  static final headline = _s(17, 22, FontWeight.w600, -.011);
  static final body = _s(17, 22, FontWeight.w400, -.011);
  static final sub = _s(15, 20, FontWeight.w400, -.009);
  static final foot = _s(13, 18, FontWeight.w400, -.003);
  static final caption = _s(12, 16, FontWeight.w400);

  // Admin (desktop).
  static final display = _s(32, 40, FontWeight.w700, -.02);
  static final h1 = _s(24, 32, FontWeight.w600, -.01);
  static final h2 = _s(20, 28, FontWeight.w600);
  static final h3 = _s(18, 24, FontWeight.w600);
  static final small = _s(14, 20, FontWeight.w400);
  static final button = _s(16, 24, FontWeight.w600);
}

extension TextStyleX on TextStyle {
  TextStyle c(Color color) => copyWith(color: color);

  /// Weight for a variable font: sets both the weight and the font axis.
  TextStyle w(FontWeight weight) => copyWith(
      fontWeight: weight, fontVariations: [FontVariation('wght', weight.value.toDouble())]);
  TextStyle get semi => w(FontWeight.w600);
  TextStyle get ink2 => c(C.ink2);
}

SizedBox gap(double h) => SizedBox(height: h);
SizedBox hgap(double w) => SizedBox(width: w);
