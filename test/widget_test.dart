import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carbon_app/auth/auth_page.dart';
import 'package:carbon_app/quiz/questions.dart';

// These tests avoid Firebase, which is not available in unit tests.
void main() {
  testWidgets('sign-in screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthPage()));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Password'), findsOneWidget);
  });

  test('carbon score stays within 0-100', () {
    expect(computePercentage([]), 0);
    // The worst answer to all 15 questions
    expect(computePercentage(List.filled(15, 3)), 100);
  });
}
