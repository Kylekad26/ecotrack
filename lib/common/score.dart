/// The whole carbon score, in one place. Lower is better, from 0 to 100.
///
/// score = quiz score + what you did in the last 7 days
///
/// * Quiz score: 0 if every answer is the greenest one, 100 if every answer is
///   the worst one.
/// * Each day, every green action takes points off and every high-carbon action
///   adds points. An action counts once a day, however often it is logged.
/// * One day can move the score by at most [dayLimit], and the last seven days
///   together by at most [weekLimit]. Older days stop counting.
///
/// These weights are this app's own estimates, not a scientific measurement.
///
/// Chart and streak calculations for the daily eco log. Days are keyed
/// `yyyy-mm-dd`, the same as the `habits/{uid}/logs` document IDs.
library;

import 'package:flutter/material.dart';

const dayLimit = 5;
const weekLimit = 15;

class EcoAction {
  final String id;
  final String label;

  /// Change to the score on a day it happens. Negative is greener.
  final int change;

  const EcoAction(this.id, this.label, this.change);
}

/// Green actions share their ids with the Weekly Habits checklist.
const ecoActions = [
  EcoAction('walk_cycle', 'Walked or cycled', -2),
  EcoAction('public_transport', 'Used public transport', -2),
  EcoAction('plant_meal', 'Ate a plant-based meal', -1),
  EcoAction('no_ac', 'Skipped or limited AC and heating', -2),
  EcoAction('lights_off', 'Switched off unused lights', -1),
  EcoAction('short_shower', 'Took a short shower', -1),
  EcoAction('reusable', 'Used a reusable bag or bottle', -1),
  EcoAction('segregate', 'Separated or recycled waste', -1),
  EcoAction('no_delivery', 'Cooked instead of ordering in', -1),
  EcoAction('mindful_purchase', 'Skipped an unneeded purchase', -1),
  EcoAction('drove_alone', 'Drove alone', 3),
  EcoAction('flight', 'Took a flight', 5),
  EcoAction('meat_heavy', 'Ate a meat-heavy meal', 2),
  EcoAction('delivery', 'Ordered food delivery', 1),
  EcoAction('long_ac', 'Ran AC or heating for hours', 2),
  EcoAction('wasted', 'Threw away food or single-use items', 1),
  EcoAction('new_stuff', 'Bought something new and unneeded', 1),
];

EcoAction? actionById(String id) {
  for (final a in ecoActions) {
    if (a.id == id) return a;
  }
  return null;
}

/// Quiz points mapped onto 0–100 between the greenest and worst possible total.
int quizScore(int points, {required int min, required int max}) =>
    ((points - min) * 100 / (max - min)).clamp(0, 100).round();

/// How far one day's actions move the score.
int dayChange(Iterable<String> ids) {
  var total = 0;
  for (final id in ids.toSet()) {
    total += actionById(id)?.change ?? 0;
  }
  return total.clamp(-dayLimit, dayLimit);
}

/// How far the seven days ending on [day] move the score.
int weekChange(Map<String, Set<String>> actionsByDay, DateTime day) {
  var total = 0;
  for (var i = 0; i < 7; i++) {
    final key = dayKey(DateTime(day.year, day.month, day.day - i));
    total += dayChange(actionsByDay[key] ?? const <String>{});
  }
  return total.clamp(-weekLimit, weekLimit);
}

int scoreOn(int quiz, Map<String, Set<String>> actionsByDay, DateTime day) =>
    (quiz + weekChange(actionsByDay, day)).clamp(0, 100);

/// Lifetime reward points: ten for every green action on every day.
int ecoPointsFor(Map<String, Set<String>> actionsByDay) {
  var total = 0;
  for (final ids in actionsByDay.values) {
    total += ids.where((id) => (actionById(id)?.change ?? 0) < 0).length * 10;
  }
  return total;
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime _daysBefore(DateTime d, int n) => DateTime(d.year, d.month, d.day - n);

/// Consecutive logged days ending today. A day not yet logged today does not
/// break a streak that ran up to yesterday.
int currentStreak(Set<String> loggedDays, DateTime today) {
  var day = loggedDays.contains(dayKey(today)) ? today : _daysBefore(today, 1);
  var streak = 0;
  while (loggedDays.contains(dayKey(day))) {
    streak++;
    day = _daysBefore(day, 1);
  }
  return streak;
}

/// Scores for the seven days ending today, oldest first. A day without a log
/// keeps the previous score, days before the first log are null, and today is
/// always [currentScore].
List<double?> weekScores(
  Map<String, int> scoresByDay,
  double currentScore,
  DateTime today,
) {
  // yyyy-mm-dd keys sort in date order.
  final keys = scoresByDay.keys.toList()..sort();
  return List.generate(7, (i) {
    if (i == 6) return currentScore;
    final key = dayKey(_daysBefore(today, 6 - i));
    final latest = keys.lastWhere(
      (k) => k.compareTo(key) <= 0,
      orElse: () => '',
    );
    return scoresByDay[latest]?.toDouble();
  });
}

/// Short weekday names for the same seven days.
List<String> weekLabels(DateTime today) {
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return List.generate(7, (i) => names[_daysBefore(today, 6 - i).weekday - 1]);
}

// ─── Carbon Service ───────────────────────────────────────────────────────────
class CarbonService {
  static String getLevel(int pct) => getAvatarTitle(getAvatarLevel(pct));

  static int getAvatarLevel(int pct) {
    if (pct <= 25) return 4;
    if (pct <= 50) return 3;
    if (pct <= 75) return 2;
    return 1;
  }

  static String getAvatarTitle(int level) {
    switch (level) {
      case 4:
        return 'Earth Warrior 🌍';
      case 3:
        return 'Banyan Guardian 🌳';
      case 2:
        return 'Green Sapling 🌿';
      default:
        return 'Eco Seedling 🌱';
    }
  }

  static IconData getAvatarIcon(int level) {
    switch (level) {
      case 4:
        return Icons.public_rounded;
      case 3:
        return Icons.park_rounded;
      case 2:
        return Icons.eco_rounded;
      default:
        return Icons.grass_rounded;
    }
  }
}
