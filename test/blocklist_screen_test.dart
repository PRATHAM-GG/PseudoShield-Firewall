import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pseudoshield/features/blocklist/blocklist_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // google_fonts kicks off font loads eagerly when styles are created. Those
  // loads cannot succeed in a unit test (no bundled assets, no network), and
  // google_fonts reports the failure with debugPrint — silence that expected
  // noise per-test (same approach as dashboard_test/theme_test).
  GoogleFonts.config.allowRuntimeFetching = false;

  late TestDefaultBinaryMessenger messenger;
  // Mirror of the bridge's blocklist so add/remove round-trip through the
  // mocked channel and the screen can reload after each mutation.
  late List<String> blocked;
  String? lastAddDomain;
  String? lastRemoveDomain;

  setUp(() {
    messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    blocked = <String>['evil.com', 'tracker.net'];
    lastAddDomain = null;
    lastRemoveDomain = null;
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      (call) async {
        switch (call.method) {
          case 'getBlockedDomains':
            return List<String>.from(blocked);
          case 'addBlockedDomain':
            lastAddDomain = call.arguments['domain'] as String?;
            blocked.add(call.arguments['domain'] as String);
            return true;
          case 'removeBlockedDomain':
            lastRemoveDomain = call.arguments['domain'] as String?;
            blocked.remove(call.arguments['domain'] as String);
            return true;
          default:
            return null;
        }
      },
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      null,
    );
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: BlocklistScreen()));
    // Bridge futures are synchronous; drain the async load microtask and the
    // resulting setState rebuild with a timed pump.
    await tester.pump(const Duration(seconds: 1));
  }

  group('BlocklistScreen', () {
    testWidgets('renders the input field, ADD button, and each blocked domain', (
      WidgetTester tester,
    ) async {
      await pumpScreen(tester);

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('ADD'), findsOneWidget);
      expect(find.text('evil.com'), findsOneWidget);
      expect(find.text('tracker.net'), findsOneWidget);
    });

    testWidgets('add flow calls addBlockedDomain with the typed domain', (
      WidgetTester tester,
    ) async {
      await pumpScreen(tester);

      await tester.enterText(find.byType(TextField), 'scam.example');
      await tester.tap(find.text('ADD'));
      await tester.pump(const Duration(seconds: 1));

      expect(lastAddDomain, 'scam.example');
      expect(find.text('scam.example'), findsOneWidget);
    });

    testWidgets('duplicate add is deduped (case-insensitive)', (
      WidgetTester tester,
    ) async {
      await pumpScreen(tester);

      await tester.enterText(find.byType(TextField), 'EVIL.COM');
      await tester.tap(find.text('ADD'));
      await tester.pump(const Duration(seconds: 1));

      // Bridge not called for a domain already present (case-insensitive).
      expect(lastAddDomain, isNull);
      // Still exactly one row for evil.com.
      expect(find.text('evil.com'), findsNWidgets(1));
    });

    testWidgets('delete flow calls removeBlockedDomain and removes the row', (
      WidgetTester tester,
    ) async {
      await pumpScreen(tester);

      await tester.tap(find.byIcon(Icons.delete).first);
      await tester.pump(const Duration(seconds: 1));

      expect(lastRemoveDomain, 'evil.com');
      expect(find.text('evil.com'), findsNothing);
    });
  });
}
