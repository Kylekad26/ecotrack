import 'package:flutter/material.dart';

import '../main.dart';

/// One realistic change: move a quiz answer one option greener.
class ActionStep {
  const ActionStep({
    required this.question,
    required this.current,
    required this.target,
    required this.pointsSaved,
  });

  final String question;
  final String current;
  final String target;
  final int pointsSaved;
}

/// The [limit] one-step changes that save the most points, biggest first.
/// Options in each [Question] are ordered from greenest to least green.
List<ActionStep> buildActionPlan(
  List<Question> questions,
  List<int> answers, {
  int limit = 3,
}) {
  final steps = <ActionStep>[];
  for (var i = 0; i < answers.length && i < questions.length; i++) {
    final q = questions[i];
    final a = answers[i];
    if (a <= 0 || a >= q.options.length) continue;
    steps.add(
      ActionStep(
        question: q.text,
        current: q.options[a],
        target: q.options[a - 1],
        pointsSaved: q.points[a] - q.points[a - 1],
      ),
    );
  }
  steps.sort((a, b) => b.pointsSaved.compareTo(a.pointsSaved));
  return steps.take(limit).toList();
}

class ActionPlanPage extends StatelessWidget {
  const ActionPlanPage({
    super.key,
    required this.questions,
    required this.answers,
  });

  final List<Question> questions;
  final List<int> answers;

  @override
  Widget build(BuildContext context) {
    final steps = buildActionPlan(questions, answers);
    final saved = steps.fold(0, (sum, s) => sum + s.pointsSaved);
    final now = computePercentage(answers);
    final after = percentageForPoints(computeTotalPoints(answers) - saved);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('My Action Plan')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            steps.isEmpty
                ? 'You already picked the greenest answer to every question.'
                : 'Make these changes to go from $now% to $after% '
                      '(lower is better).',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          for (final (i, step) in steps.indexed)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text(step.question),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Now: ${step.current}\n'
                    'Try: ${step.target}\n'
                    'Saves ${step.pointsSaved} points',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
