import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pseudoshield/features/firewall/rule_engine.dart';
import 'package:pseudoshield/features/schedule/schedule_editor_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestDefaultBinaryMessenger messenger;
  String? lastMethod;
  List<dynamic>? lastArgs;

  setUp(() {
    messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    lastMethod = null;
    lastArgs = null;
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      (call) async {
        lastMethod = call.method;
        lastArgs = call.arguments as List<dynamic>?;
        return true;
      },
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(const MethodChannel('pseudoshield/firewall'), null);
  });

  Future<void> pumpEditor(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleEditorScreen(
          packageName: 'com.example.game',
          rule: Rule(
            wifi: Decision.block,
            mobile: Decision.allow,
            schedule: Schedule(
              enabled: false,
              start: TimeOfDay(hour: 9, minute: 0),
              end: TimeOfDay(hour: 17, minute: 0),
              days: const <int>{1, 2, 3, 4, 5},
            ),
          ),
        ),
      ),
    );
    // Bridge futures are synchronous; drain the initial build with a timed pump.
    await tester.pump(const Duration(seconds: 1));
  }

  group('ScheduleEditorScreen', () {
    testWidgets('renders the package, day chips, start/end times, and SAVE', (
      WidgetTester tester,
    ) async {
      await pumpEditor(tester);

      expect(find.text('com.example.game'), findsOneWidget);
      for (final day in const <String>['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN']) {
        expect(find.text(day), findsOneWidget);
      }
      expect(find.text('09:00'), findsOneWidget);
      expect(find.text('17:00'), findsOneWidget);
      expect(find.text('SAVE'), findsOneWidget);
    });

    testWidgets('MON-FRI chips are active and SAT/SUN inactive by default', (
      WidgetTester tester,
    ) async {
      await pumpEditor(tester);

      final selectedDays = find.byType(FilterChip).evaluate().where((element) {
        return (element.widget as FilterChip).selected;
      }).length;
      expect(selectedDays, 5);
      // SAT and SUN are present but not selected.
      expect(find.text('SAT'), findsOneWidget);
      expect(find.text('SUN'), findsOneWidget);
    });

    testWidgets('toggling a day chip updates the SAVE payload', (
      WidgetTester tester,
    ) async {
      await pumpEditor(tester);

      await tester.tap(find.text('SAT').first);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('SAVE'));
      await tester.pump(const Duration(seconds: 1));

      expect(lastMethod, 'setAppRule');
      final json = jsonDecode(lastArgs![3] as String) as Map<String, dynamic>;
      expect(json['days'], <int>[1, 2, 3, 4, 5, 6]);
      expect(json['enabled'], isFalse);
    });

    testWidgets('the start/end time pickers set times in the SAVE payload', (
      WidgetTester tester,
    ) async {
      await pumpEditor(tester);

      // Open the start picker and switch to keyboard entry mode.
      await tester.tap(find.byIcon(Icons.access_time).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();

      // Type 08:30 into the hour/minute fields, then confirm.
      await tester.enterText(find.byType(TextFormField).first, '08');
      await tester.enterText(find.byType(TextFormField).last, '30');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('08:30'), findsOneWidget);

      await tester.tap(find.text('SAVE'));
      await tester.pump(const Duration(seconds: 1));

      expect(lastMethod, 'setAppRule');
      final json = jsonDecode(lastArgs![3] as String) as Map<String, dynamic>;
      expect(json['start'], '08:30');
      expect(json['end'], '17:00');
      expect(json['days'], <int>[1, 2, 3, 4, 5]);
    });

    testWidgets('SAVE sends the pinned schedule JSON with the rule policies', (
      WidgetTester tester,
    ) async {
      await pumpEditor(tester);

      await tester.tap(find.text('SAVE'));
      await tester.pump(const Duration(seconds: 1));

      expect(lastMethod, 'setAppRule');
      expect(
        lastArgs,
        <String?>[
          'com.example.game',
          'BLOCK',
          'ALLOW',
          '{"enabled":false,"start":"09:00","end":"17:00","days":[1,2,3,4,5]}',
        ],
      );
    });
  });
}
