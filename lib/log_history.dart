/// Chart and streak calculations for the daily eco log. Days are keyed
/// `yyyy-mm-dd`, the same as the `habits/{uid}/logs` document IDs.
library;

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
