import 'package:carbon_app/quiz/questions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carbon_app/menu/action_plan_page.dart';

const questions = [
  Question(
    text: 'Travel',
    options: ['walk', 'bus', 'car'],
    points: [5, 20, 70],
  ),
  Question(text: 'Food', options: ['plants', 'mixed'], points: [10, 40]),
  Question(text: 'Lights', options: ['off', 'on'], points: [5, 15]),
];

void main() {
  test('biggest one-step savings come first and green answers are skipped', () {
    final plan = buildActionPlan(questions, [2, 1, 0]);
    expect(plan.map((s) => s.question), ['Travel', 'Food']);
    expect(plan.first.target, 'bus');
    expect(plan.first.pointsSaved, 50);
  });

  test('plan is limited', () {
    expect(buildActionPlan(questions, [2, 1, 1], limit: 1), hasLength(1));
  });

  testWidgets('all-green answers show the congratulation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ActionPlanPage(questions: questions, answers: [0, 0, 0]),
      ),
    );
    expect(find.textContaining('greenest answer'), findsOneWidget);
  });
}
