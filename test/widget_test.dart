import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pseudoshield/main.dart';

void main() {
  testWidgets('spike home shows start FAB', (WidgetTester tester) async {
    await tester.pumpWidget(const SpikeApp());

    expect(find.text('PseudoShield spike'), findsOneWidget);
    expect(find.text('Attribution spike: Stopped'), findsOneWidget);
    expect(find.byIcon(Icons.power_settings_new), findsOneWidget);
  });
}
