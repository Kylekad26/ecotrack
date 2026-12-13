import 'package:flutter/material.dart';
import '../common/cozy.dart';
import '../common/navigation.dart';
import '../quiz/questions.dart';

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
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('My Action Plan'),
      ),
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
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: Cozy.box(context),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CozyBubble(
                    const [
                      Icons.looks_one_rounded,
                      Icons.looks_two_rounded,
                      Icons.looks_3_rounded,
                    ][i % 3],
                    i,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(step.question, style: textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(
                          'Now: ${step.current}\n'
                          'Try: ${step.target}\n'
                          'Saves ${step.pointsSaved} points',
                          style: const TextStyle(color: Cozy.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
