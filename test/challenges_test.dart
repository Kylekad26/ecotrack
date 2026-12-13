import 'package:flutter_test/flutter_test.dart';
import 'package:carbon_app/track/challenges.dart';
import 'package:carbon_app/menu/leaderboard_page.dart';

void main() {
  final monday = DateTime(2024, 1, 1);

  test('the challenge is the same all week and changes the next', () {
    expect(challengeFor(DateTime(2024, 1, 7)), challengeFor(monday));
    expect(challengeFor(DateTime(2024, 1, 8)), isNot(challengeFor(monday)));
  });

  test('progress counts days, not actions, and wins add up', () {
    // The first challenge: car-free on 3 days.
    final days = {
      '2024-01-01': {'walk_cycle', 'public_transport'},
      '2024-01-02': {'walk_cycle'},
      '2024-01-03': {'flight'},
    };
    expect(challengeProgress(days, monday), 2);
    expect(challengesWon(days, DateTime(2024, 1, 4)), 0);
    days['2024-01-04'] = {'public_transport'};
    expect(challengesWon(days, DateTime(2024, 1, 20)), 1);
  });

  test('the default leaderboard name reveals nothing', () {
    expect(defaultName('abc123'), matches(r'^Eco friend \d{4}$'));
    expect(defaultName('abc123'), defaultName('abc123'));
  });
}
