import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../common/cozy.dart';
import '../common/navigation.dart';
import '../common/score.dart';
import '../common/theme.dart';
import '../quiz/questions.dart';

// ─── Carbon Dashboard Page ────────────────────────────────────────────────────
class CarbonDashboardPage extends StatelessWidget {
  final List<double?> weeklyScores;
  final List<String> days;
  final List<int> answers;
  const CarbonDashboardPage({
    super.key,
    required this.weeklyScores,
    required this.days,
    required this.answers,
  });

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = weeklyScores.last!.toInt();

    return Scaffold(
      appBar: AppBar(
        leading: const MenuButton(),
        title: const Text('Carbon Dashboard'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: Cozy.solid(accent),
            child: Row(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: current / 100),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOut,
                  builder: (_, val, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 80,
                        height: 80,
                        child: CircularProgressIndicator(
                          value: val,
                          strokeWidth: 7,
                          backgroundColor: Cozy.darken(accent),
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '${(val * 100).toInt()}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Today\'s Carbon Score',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CarbonService.getLevel(current),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Lower % = better 🌿',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Weekly Progress',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Carbon score over 7 days (lower = more eco-friendly)',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white54 : Colors.black45,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 240,
            padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
            decoration: Cozy.box(context),
            child: BarChart(
              BarChartData(
                maxY: 100,
                minY: 0,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: Cozy.outline(context), strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: 25,
                      getTitlesWidget: (val, _) => Text(
                        '${val.toInt()}',
                        style: TextStyle(
                          fontSize: 10,
                          color: isDark ? Colors.white38 : Colors.black38,
                        ),
                      ),
                    ),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, _) {
                        final i = val.toInt();
                        if (i < 0 || i >= days.length) return const SizedBox();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            days[i],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i == 6
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: i == 6
                                  ? accent
                                  : (isDark ? Colors.white54 : Colors.black45),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(weeklyScores.length, (i) {
                  final isToday = i == weeklyScores.length - 1;
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: weeklyScores[i] ?? 0,
                        width: 18,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                        color: isToday
                            ? accent
                            : Cozy.tint(context, accent, 0.60),
                      ),
                    ],
                  );
                }),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => accent,
                    getTooltipItem: (group, _, rod, _) =>
                        weeklyScores[group.x] == null
                        ? null
                        : BarTooltipItem(
                            '${rod.toY.toInt()}%\n${rod.toY <= 40
                                ? "🌿 Great"
                                : rod.toY <= 65
                                ? "⚠️ Okay"
                                : "🔴 High"}',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Category Breakdown',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _CategoryRow(
            label: 'Transport',
            pointsEarned: answers.isNotEmpty
                ? quizQuestions[0].points[answers[0]]
                : 20,
            maxPoints: 70,
            accent: accent,
          ),
          _CategoryRow(
            label: 'Energy Use',
            pointsEarned: answers.length > 2
                ? quizQuestions[2].points[answers[2]]
                : 30,
            maxPoints: 80,
            accent: accent,
          ),
          _CategoryRow(
            label: 'Waste',
            pointsEarned: answers.length > 6
                ? quizQuestions[6].points[answers[6]]
                : 30,
            maxPoints: 75,
            accent: accent,
          ),
          _CategoryRow(
            label: 'Diet',
            pointsEarned: answers.length > 4
                ? quizQuestions[4].points[answers[4]]
                : 25,
            maxPoints: 75,
            accent: accent,
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final String label;
  final int pointsEarned;
  final int maxPoints;
  final Color accent;
  const _CategoryRow({
    required this.label,
    required this.pointsEarned,
    required this.maxPoints,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final pct = pointsEarned / maxPoints;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              Text(
                '$pointsEarned / $maxPoints pts',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pct),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOut,
              builder: (_, val, _) => LinearProgressIndicator(
                value: val,
                minHeight: 8,
                backgroundColor: Cozy.tint(context, accent, 0.20),
                valueColor: AlwaysStoppedAnimation(accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
