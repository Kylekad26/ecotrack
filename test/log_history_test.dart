import 'package:flutter_test/flutter_test.dart';
import 'package:carbon_app/common/score.dart';

void main() {
  final today = DateTime(2026, 3, 2); // a Monday, just after a month boundary

  test('streak counts back across months', () {
    expect(currentStreak({'2026-03-02', '2026-03-01', '2026-02-28'}, today), 3);
  });

  test('streak survives until today is over, but not a missed day', () {
    expect(currentStreak({'2026-03-01'}, today), 1);
    expect(currentStreak({'2026-02-28'}, today), 0);
    expect(currentStreak({}, today), 0);
  });

  test('chart carries scores forward and leaves earlier days empty', () {
    final scores = {'2026-02-26': 60, '2026-02-28': 40};
    expect(weekScores(scores, 35, today), [
      null,
      null,
      60.0,
      60.0,
      40.0,
      40.0,
      35.0,
    ]);
    expect(weekLabels(today).first, 'Tue');
    expect(weekLabels(today).last, 'Mon');
  });

  test('a log older than the window still sets the starting score', () {
    expect(weekScores({'2026-01-01': 70}, 50, today).first, 70.0);
  });
}
