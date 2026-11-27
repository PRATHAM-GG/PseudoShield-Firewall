import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pseudoshield/features/firewall/app_rule_screen.dart';
import 'package:pseudoshield/features/firewall/new_app_prompt.dart';
import 'package:pseudoshield/shell/app_shell.dart';

/// Simulates the native host pushing a `newAppBlocked(packageName)` event on
/// the `pseudoshield/newapp` event channel. EventChannel host->Flutter events
/// are encoded as a success envelope whose result is the event payload.
void emitNewAppBlocked(TestDefaultBinaryMessenger messenger, String packageName) {
  final bytes = const StandardMethodCodec().encodeSuccessEnvelope(packageName);
  messenger.handlePlatformMessage('pseudoshield/newapp', bytes, (ByteData? _) {});
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      (call) async {
        switch (call.method) {
          case 'getFirewallState':
            return false;
          case 'isDefaultDenyEnabled':
            return false;
          case 'getRules':
            return <dynamic>[];
          case 'getInstalledApps':
            return <dynamic>[];
          case 'getFeedStatus':
            return <String, dynamic>{'count': 0, 'url': '', 'lastSyncAt': null};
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

  Future<void> pumpShell(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppShell()));
    await tester.pump(const Duration(seconds: 1));
  }

  group('AppShell', () {
    testWidgets('renders the tab bar without crashing', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester);
      expect(find.byType(AppShell), findsOneWidget);
    });

    testWidgets('newAppBlocked stream shows the default-deny dialog', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester);

      // No dialog before an event.
      expect(find.byType(NewAppPromptScreen), findsNothing);

      emitNewAppBlocked(messenger, 'com.gamezone');
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(NewAppPromptScreen), findsOneWidget);
      expect(find.text('com.gamezone installed'), findsOneWidget);
    });

    testWidgets('dialog REVIEW navigates to the app rule screen', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester);

      emitNewAppBlocked(messenger, 'com.gamezone');
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text('REVIEW'));
      await tester.pumpAndSettle();

      expect(find.byType(AppRuleScreen), findsOneWidget);
    });

    testWidgets('dialog CANCEL dismisses the prompt', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester);

      emitNewAppBlocked(messenger, 'com.gamezone');
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();

      expect(find.byType(NewAppPromptScreen), findsNothing);
    });
  });
}
