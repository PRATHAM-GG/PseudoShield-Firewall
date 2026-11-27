import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pseudoshield/core/theme/app_theme.dart';
import 'package:pseudoshield/core/theme/tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // google_fonts kicks off font loads eagerly when styles are created. Those
  // loads cannot succeed in a unit test (no bundled assets, no network), and
  // google_fonts reports the failure with debugPrint — silence that expected
  // noise. This test asserts token/theme values, not font loading.
  GoogleFonts.config.allowRuntimeFetching = false;
  debugPrint = (String? message, {int? wrapWidth}) {};

  group('buildAppTheme', () {
    test('scaffold background is DESIGN.md background #0F0F11', () {
      expect(
        buildAppTheme().scaffoldBackgroundColor,
        const Color(0xFF0F0F11),
      );
    });

    test('cards carry no elevation shadow (elevation == 0)', () {
      expect(buildAppTheme().cardTheme.elevation, 0);
    });
  });

  group('PsColors', () {
    test('blocked exists with value #F7A5A5', () {
      expect(PsColors.blocked, const Color(0xFFF7A5A5));
    });

    test('allowed exists with value #4ADE80', () {
      expect(PsColors.allowed, const Color(0xFF4ADE80));
    });
  });

  group('PsType', () {
    test('labelUpper letterSpacing is 1.44', () {
      expect(PsType.labelUpper.letterSpacing, 1.44);
    });
  });
}
