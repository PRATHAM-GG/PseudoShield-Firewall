import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

/// Builds the PseudoShield midnight dashboard theme.
///
/// Dark-only, flat: cards separate by hairline border, never by elevation
/// (DESIGN.md "Elevation & Depth"). Fonts are wired through `google_fonts`
/// — Space Grotesk 900 for display/numerals, Plus Jakarta Sans 700/500 for
/// labels and body, JetBrains Mono 500 for inline data ratios.
ThemeData buildAppTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);

  return base.copyWith(
    scaffoldBackgroundColor: PsColors.background,
    colorScheme: base.colorScheme.copyWith(
      primary: PsColors.primary,
      secondary: PsColors.secondary,
      surface: PsColors.surface,
      onSurface: PsColors.onSurface,
      onSurfaceVariant: PsColors.onSurfaceVariant,
      error: PsColors.error,
    ),
    textTheme: _textTheme(),
    cardTheme: CardThemeData(
      elevation: 0,
      color: PsColors.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: PsColors.border),
      ),
    ),
  );
}

/// Maps every [PsType] token onto a [TextTheme] slot, registering its
/// `google_fonts` family: Space Grotesk (900/700), Plus Jakarta Sans
/// (700/500), JetBrains Mono (500).
TextTheme _textTheme() {
  return TextTheme(
    displayLarge: GoogleFonts.spaceGrotesk(textStyle: PsType.displayLg),
    displayMedium: GoogleFonts.spaceGrotesk(textStyle: PsType.displayMd),
    headlineLarge: GoogleFonts.spaceGrotesk(textStyle: PsType.numeralXl),
    headlineMedium: GoogleFonts.spaceGrotesk(textStyle: PsType.headlineMd),
    titleLarge: GoogleFonts.spaceGrotesk(textStyle: PsType.numeralLg),
    bodyMedium: GoogleFonts.plusJakartaSans(textStyle: PsType.bodyMd),
    bodySmall: GoogleFonts.plusJakartaSans(textStyle: PsType.bodySm),
    labelLarge: GoogleFonts.plusJakartaSans(textStyle: PsType.labelUpper),
    labelSmall: GoogleFonts.plusJakartaSans(textStyle: PsType.labelMicro),
    titleSmall: GoogleFonts.jetBrainsMono(textStyle: PsType.numeralMono),
  );
}
