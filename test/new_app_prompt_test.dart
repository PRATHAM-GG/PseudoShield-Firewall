import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pseudoshield/features/firewall/app_rule_screen.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';
import 'package:pseudoshield/features/firewall/new_app_prompt.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      null,
    );
  });

  group('FirewallBridge.defaultDeny', () {
    test('setDefaultDeny invokes the channel with {"enabled": true}', () async {
      dynamic receivedArgs;
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          receivedArgs = call.arguments;
          return true;
        },
      );

      await FirewallBridge.setDefaultDeny(true);

      expect(receivedArgs, <String, dynamic>{'enabled': true});
    });

    test('setDefaultDeny invokes the channel with {"enabled": false}', () async {
      dynamic receivedArgs;
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          receivedArgs = call.arguments;
          return true;
        },
      );

      await FirewallBridge.setDefaultDeny(false);

      expect(receivedArgs, <String, dynamic>{'enabled': false});
    });

    test('isDefaultDenyEnabled returns the host bool', () async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async => true,
      );
      expect(await FirewallBridge.isDefaultDenyEnabled(), isTrue);
    });
  });

  group('NewAppPromptScreen', () {
    testWidgets('shows the blocked message and REVIEW/CANCEL actions', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewAppPromptScreen(packageName: 'GameZone'),
          ),
        ),
      );

      expect(find.text('GameZone installed'), findsOneWidget);
      expect(
        find.text('GameZone installed — BLOCKED until you allow.'),
        findsOneWidget,
      );
      expect(find.text('REVIEW'), findsOneWidget);
      expect(find.text('CANCEL'), findsOneWidget);
    });

    testWidgets('REVIEW navigates to that app\'s rule screen', (
      WidgetTester tester,
    ) async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          if (call.method == 'getRules') {
            return <dynamic>[];
          }
          return null;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewAppPromptScreen(packageName: 'GameZone'),
          ),
        ),
      );

      await tester.tap(find.text('REVIEW'));
      await tester.pumpAndSettle();

      expect(find.byType(AppRuleScreen), findsOneWidget);
    });

    testWidgets('CANCEL invokes onCancel', (
      WidgetTester tester,
    ) async {
      bool cancelled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewAppPromptScreen(
              packageName: 'GameZone',
              onCancel: () => cancelled = true,
            ),
          ),
        ),
      );

      await tester.tap(find.text('CANCEL'));

      expect(cancelled, isTrue);
    });
  });
}
