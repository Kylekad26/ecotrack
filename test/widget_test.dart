import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carbon_app/main.dart';

// These tests avoid Firebase, which is not available in unit tests.
void main() {
  testWidgets('sign-in screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthPage()));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Password'), findsOneWidget);
  });

  test('carbon score stays within 0-100', () {
    expect(computePercentage([]), 0);
    expect(computePercentage(List.filled(12, 3)), inInclusiveRange(0, 100));
  });
}
