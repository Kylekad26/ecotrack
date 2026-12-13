import 'package:flutter_test/flutter_test.dart';
import 'package:carbon_app/common/score.dart';

void main() {
  final today = DateTime(2026, 3, 2);

  test('quiz score runs from the greenest to the worst total', () {
    expect(quizScore(115, min: 115, max: 1075), 0);
    expect(quizScore(1075, min: 115, max: 1075), 100);
    expect(quizScore(595, min: 115, max: 1075), 50);
  });

  test('an action counts once and a day is capped', () {
    expect(dayChange(['walk_cycle', 'walk_cycle']), -2);
    expect(dayChange(['drove_alone']), 3);
    expect(
      dayChange(['walk_cycle', 'public_transport', 'no_ac', 'plant_meal']),
      -dayLimit,
    );
    expect(dayChange(['made_up']), 0);
  });

  test('only the last seven days count, up to the weekly limit', () {
    final green = {'walk_cycle', 'public_transport', 'no_ac'};
    final days = {
      for (final d in ['03-02', '03-01', '02-28', '02-27']) '2026-$d': green,
    };
    expect(weekChange(days, today), -weekLimit);
    expect(weekChange({'2026-02-23': green}, today), 0);
    expect(scoreOn(10, days, today), 0);
    expect(scoreOn(50, {}, today), 50);
  });

  test('eco points reward green actions only', () {
    expect(
      ecoPointsFor({
        '2026-03-01': {'walk_cycle', 'flight'},
        '2026-03-02': {'reusable'},
      }),
      20,
    );
  });
}
