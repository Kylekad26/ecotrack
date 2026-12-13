/// One small goal a week, the same for everyone, measured from tracked actions.
library;

import 'package:flutter/material.dart';
import '../common/activity.dart';
import '../common/cozy.dart';
import '../common/score.dart';

class Challenge {
  final String title;
  final Set<String> actions;

  /// Days in the week that need one of [actions].
  final int days;
  const Challenge(this.title, this.actions, this.days);
}

const challenges = [
  Challenge('Go car-free on 3 days', {'walk_cycle', 'public_transport'}, 3),
  Challenge('Eat plant-based on 4 days', {'plant_meal'}, 4),
  Challenge('Cool down less: skip AC on 3 days', {'no_ac'}, 3),
  Challenge('Separate your waste on 5 days', {'segregate'}, 5),
  Challenge('Carry your own bag or bottle on 4 days', {'reusable'}, 4),
  Challenge('Cook instead of ordering on 4 days', {'no_delivery'}, 4),
  Challenge('Take short showers on 5 days', {'short_shower'}, 5),
];

DateTime mondayOf(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

Challenge challengeFor(DateTime day) {
  final monday = mondayOf(day);
  // Counted in UTC so that clock changes cannot shift the week.
  final weeks =
      DateTime.utc(
        monday.year,
        monday.month,
        monday.day,
      ).difference(DateTime.utc(2024, 1, 1)).inDays ~/
      7;
  return challenges[weeks % challenges.length];
}

/// Days of [day]'s week that count towards its challenge so far.
int challengeProgress(Map<String, Set<String>> days, DateTime day) {
  final challenge = challengeFor(day);
  final monday = mondayOf(day);
  var done = 0;
  for (var i = 0; i < 7; i++) {
    final key = dayKey(DateTime(monday.year, monday.month, monday.day + i));
    if (days[key]?.any(challenge.actions.contains) ?? false) done++;
  }
  return done.clamp(0, challenge.days);
}

/// Weeks, up to and including this one, whose challenge was met.
int challengesWon(Map<String, Set<String>> days, DateTime today) {
  if (days.isEmpty) return 0;
  var monday = mondayOf(DateTime.parse((days.keys.toList()..sort()).first));
  var won = 0;
  while (!monday.isAfter(today)) {
    if (challengeProgress(days, monday) >= challengeFor(monday).days) won++;
    monday = DateTime(monday.year, monday.month, monday.day + 7);
  }
  return won;
}

class ChallengeCard extends StatelessWidget {
  const ChallengeCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: activity,
    builder: (context, days, _) {
      final today = DateTime.now();
      final challenge = challengeFor(today);
      final done = challengeProgress(days, today);
      final won = challengesWon(days, today);
      return CozyCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CozyBubble(
              done >= challenge.days
                  ? Icons.emoji_events_rounded
                  : Icons.flag_rounded,
              3,
              size: 48,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "This week's challenge",
                    style: TextStyle(fontSize: 12, color: Cozy.muted),
                  ),
                  Text(
                    challenge.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: done / challenge.days,
                      minHeight: 10,
                      backgroundColor: Cozy.outline(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    done >= challenge.days
                        ? 'Done! Challenges won: $won'
                        : '$done of ${challenge.days} days · won so far: $won',
                    style: const TextStyle(fontSize: 12, color: Cozy.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
