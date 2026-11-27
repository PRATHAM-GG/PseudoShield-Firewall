import 'package:flutter/material.dart';

/// Design tokens for the PseudoShield midnight dashboard.
///
/// Every value here is verbatim from the `DESIGN.md` frontmatter
/// (colors and typography sections). Do not invent new hues or weights;
/// the palette is closed (see DESIGN.md "Don't" list).
class PsColors {
  const PsColors._();

  // Three-layer dark stack.
  static const Color background = Color(0xFF0F0F11);
  static const Color surface = Color(0xFF1A1A1C);
  static const Color surfaceAlt = Color(0xFF27272A);

  // Foregrounds.
  static const Color onSurface = Color(0xFFFAFAFA);
  static const Color onSurfaceVariant = Color(0xFFA1A1AA);
  static const Color border = Color(0xFF3F3F46);

  // Categorical palette.
  static const Color primary = Color(0xFFF7A5A5); // coral
  static const Color secondary = Color(0xFF8E99F3); // periwinkle
  static const Color accent = Color(0xFFFCE570); // butter-yellow
  static const Color success = Color(0xFF4ADE80); // mint
  static const Color error = Color(0xFFEF4444);
  static const Color chartViolet = Color(0xFFC084FC);
  static const Color chartCoral = Color(0xFFFF8577);

  // Semantic status aliases (firewall domain meanings).
  static const Color blocked = Color(0xFFF7A5A5);
  static const Color allowed = Color(0xFF4ADE80);
  static const Color schedule = Color(0xFFFCE570);
  static const Color usage = Color(0xFF8E99F3);
  static const Color threat = Color(0xFFC084FC);
}

/// Typography tokens for the PseudoShield midnight dashboard.
///
/// Values are verbatim from the `DESIGN.md` frontmatter `typography`
/// section: size in px, height as a line-height multiplier, and
/// letterSpacing converted from the design's em values to logical pixels
/// at each style's font size (Flutter `letterSpacing` is px; e.g.
/// 0.12em at 12px = 1.44).
///
/// Weight rule (DESIGN.md): numerals/headlines are 900, labels are 700,
/// body is 500 — no 400 or 600 anywhere.
class PsType {
  const PsType._();

  static TextStyle get displayLg => const TextStyle(
        fontFamily: 'Space Grotesk',
        fontSize: 30,
        fontWeight: FontWeight.w900,
        height: 1,
        letterSpacing: -0.75,
      );

  static TextStyle get displayMd => const TextStyle(
        fontFamily: 'Space Grotesk',
        fontSize: 24,
        fontWeight: FontWeight.w900,
        height: 1.1,
        letterSpacing: -0.48,
      );

  static TextStyle get numeralXl => const TextStyle(
        fontFamily: 'Space Grotesk',
        fontSize: 36,
        fontWeight: FontWeight.w900,
        height: 1,
        letterSpacing: -0.72,
      );

  static TextStyle get numeralLg => const TextStyle(
        fontFamily: 'Space Grotesk',
        fontSize: 24,
        fontWeight: FontWeight.w900,
        height: 1,
        letterSpacing: -0.24,
      );

  static TextStyle get headlineMd => const TextStyle(
        fontFamily: 'Space Grotesk',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.2,
      );

  static TextStyle get bodyMd => const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.5,
        letterSpacing: 0,
      );

  static TextStyle get bodySm => const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.4,
        letterSpacing: 0,
      );

  static TextStyle get labelUpper => const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 12,
        fontWeight: FontWeight.w700,
        height: 1,
        letterSpacing: 1.44,
      );

  static TextStyle get labelMicro => const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 10,
        fontWeight: FontWeight.w700,
        height: 1,
        letterSpacing: 1.0,
      );

  static TextStyle get numeralMono => const TextStyle(
        fontFamily: 'JetBrains Mono',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1,
        letterSpacing: 0,
      );
}
