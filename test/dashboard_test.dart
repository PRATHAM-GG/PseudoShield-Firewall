import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/firewall/app_rule_screen.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';
import 'package:pseudoshield/shell/app_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // google_fonts kicks off font loads eagerly when styles are created. Those
  // loads cannot succeed in a unit test (no bundled assets, no network), and
  // google_fonts reports the failure with debugPrint — silence that expected
  // noise per-test (restored in tearDown so the foundation var isn't leaked).
  GoogleFonts.config.allowRuntimeFetching = false;

  late TestDefaultBinaryMessenger messenger;
  // Stateful mirror of the firewall's running state so the master switch test
  // can observe start/stop behavior through the mocked bridge.
  bool firewallStarted = false;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    firewallStarted = false;
    // Static notifiers persist across tests; start each from a clean state.
    FirewallBridge.firewallRunning.value = false;
    FirewallBridge.rulesVersion.value = 0;
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      (call) async {
        switch (call.method) {
          case 'getInstalledApps':
            return <Map<String, dynamic>>[
              <String, dynamic>{
                'package': 'com.example.foo',
                'name': 'Foo',
                'icon': <int>[],
              },
              <String, dynamic>{
                'package': 'com.example.bar',
                'name': 'Bar',
                'icon': <int>[],
              },
            ];
          case 'getRules':
            return <Map<String, dynamic>>[
              <String, dynamic>{
                'package': 'com.example.foo',
                'wifi': 'BLOCK',
                'mobile': 'ALLOW',
              },
            ];
          case 'getFirewallState':
            return firewallStarted;
          case 'startFirewall':
            firewallStarted = true;
            return true;
          case 'stopFirewall':
            firewallStarted = false;
            return true;
          case 'setAppRule':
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
    firewallStarted = false;
  });

  Future<void> pumpShell(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppShell()));
    // Bridge futures are synchronous; drain the async load microtask and the
    // resulting setState rebuild with a timed pump.
    await tester.pump(const Duration(seconds: 1));
  }

  group('DashboardScreen rows', () {
    testWidgets('shows each installed app name', (WidgetTester tester) async {
      await pumpShell(tester);

      expect(find.text('Foo'), findsOneWidget);
      expect(find.text('Bar'), findsOneWidget);
    });

    testWidgets('renders ALLOW chip in mint and BLOCK chip in coral', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester);

      expect(find.text('BLOCK'), findsOneWidget);
      expect(find.text('ALLOW'), findsOneWidget);

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color == PsColors.blocked,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color == PsColors.allowed,
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping a row pushes AppRuleScreen with WiFi/mobile SegmentedButtons', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester);

      await tester.tap(find.text('Foo').first);
      // Pump until the pushed screen's async rule load renders its
      // SegmentedButtons (bounded to avoid spinning forever).
      // Pump until the pushed screen's async rule load renders its labels
      // (bounded to avoid spinning forever).
      for (var i = 0; i < 10 && find.text('WIFI').evaluate().isEmpty; i++) {
        await tester.pump();
      }

      expect(find.byType(AppRuleScreen), findsOneWidget);
      final screen = find.byType(AppRuleScreen).first;
      expect(
        find.descendant(of: screen, matching: find.text('WIFI')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: screen, matching: find.text('MOBILE')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: screen, matching: find.text('ALLOW')),
        findsNWidgets(2),
      );
      expect(
        find.descendant(of: screen, matching: find.text('BLOCK')),
        findsNWidgets(2),
      );
    });
  });

  group('Firewall featured tile', () {
    testWidgets('shows FIREWALL ON/OFF on the saturated accent tile', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester);

      expect(find.text('FIREWALL'), findsWidgets); // tab label + tile label
      expect(find.text('OFF'), findsOneWidget);
      // Master switch + default-deny switch.
      expect(find.byType(Switch), findsNWidgets(2));
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color == PsColors.accent,
        ),
        findsOneWidget,
      );
      expect(find.text('PRIVACY SCORE'), findsNothing);
    });

    testWidgets('switch starts the firewall and shows ON', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester);

      await tester.tap(find.byType(Switch).first);
      // _setFirewall waits 500ms before reconciling state with the service.
      await tester.pump(const Duration(seconds: 1));

      expect(firewallStarted, isTrue);
      expect(find.text('ON'), findsOneWidget);
    });

    testWidgets('switch stops the firewall and shows OFF again', (
      WidgetTester tester,
    ) async {
      firewallStarted = true;
      FirewallBridge.firewallRunning.value = true;
      await pumpShell(tester);
      expect(find.text('ON'), findsOneWidget);

      await tester.tap(find.byType(Switch).first);
      await tester.pump(const Duration(seconds: 1));

      expect(firewallStarted, isFalse);
      expect(find.text('OFF'), findsOneWidget);
    });
  });
}
