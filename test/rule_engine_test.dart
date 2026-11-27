import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pseudoshield/features/firewall/rule_engine.dart';

void main() {
  // 2026-11-24 is a Tuesday (DateTime.weekday == 2). Schedule window is
  // 09:00-17:00 on Tuesdays unless a test overrides `days`.
  const start = TimeOfDay(hour: 9, minute: 0);
  const end = TimeOfDay(hour: 17, minute: 0);

  final beforeWindow = DateTime(2026, 11, 24, 8, 59);
  final atStart = DateTime(2026, 11, 24, 9, 0);
  final inWindow = DateTime(2026, 11, 24, 12, 0);
  final atEnd = DateTime(2026, 11, 24, 17, 0);

  Rule scheduledRule({required bool enabled, Set<int> days = const {2}}) =>
      Rule(
        wifi: Decision.block,
        mobile: Decision.allow,
        schedule: Schedule(
          enabled: enabled,
          start: start,
          end: end,
          days: days,
        ),
      );

  group('decide', () {
    test('null rule -> allow (default-open per-app absence)', () {
      expect(decide(null, NetType.wifi, inWindow), Decision.allow);
      expect(decide(null, NetType.mobile, inWindow), Decision.allow);
    });

    test('wifi BLOCK + mobile ALLOW -> block on wifi only', () {
      const rule = Rule(wifi: Decision.block, mobile: Decision.allow);
      expect(decide(rule, NetType.wifi, inWindow), Decision.block);
      expect(decide(rule, NetType.mobile, inWindow), Decision.allow);
    });

    test('schedule disabled -> falls through to policy', () {
      final rule = scheduledRule(enabled: false);
      expect(decide(rule, NetType.wifi, inWindow), Decision.block);
      expect(decide(rule, NetType.mobile, inWindow), Decision.allow);
    });

    test('schedule enabled, 08:59 day in set -> policy applies', () {
      final rule = scheduledRule(enabled: true);
      expect(decide(rule, NetType.wifi, beforeWindow), Decision.block);
      expect(decide(rule, NetType.mobile, beforeWindow), Decision.allow);
    });

    test('09:00 exactly -> schedule policy', () {
      final rule = scheduledRule(enabled: true);
      expect(decide(rule, NetType.wifi, atStart), Decision.block);
      expect(decide(rule, NetType.mobile, atStart), Decision.allow);
    });

    test('17:00 exactly -> outside (end exclusive) -> policy', () {
      final rule = scheduledRule(enabled: true);
      expect(decide(rule, NetType.wifi, atEnd), Decision.block);
      expect(decide(rule, NetType.mobile, atEnd), Decision.allow);
    });

    test('day not in set -> policy', () {
      // Wednesday (3) is not in the rule's day set; now is Tuesday.
      final rule = scheduledRule(enabled: true, days: {3});
      expect(decide(rule, NetType.wifi, inWindow), Decision.block);
      expect(decide(rule, NetType.mobile, inWindow), Decision.allow);
    });
  });
}
