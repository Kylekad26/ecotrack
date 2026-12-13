import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/activity.dart';
import '../common/cozy.dart';
import '../common/location.dart';
import '../common/theme.dart';
import '../menu/leaderboard_page.dart';
import '../shell/shell.dart';
import 'questions.dart';

// ─── Result Screen ────────────────────────────────────────────────────────────
class ResultScreen extends StatefulWidget {
  final List<int> answers;
  const ResultScreen({super.key, required this.answers});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _saving = false;

  Map<String, dynamic> get _result {
    final pct = computePercentage(widget.answers);
    if (pct <= 25) {
      return {
        'rank': 'Earth Warrior 🌍',
        'desc': 'Elite status! True protector of the planet.',
        'score': pct,
      };
    }
    if (pct <= 50) {
      return {
        'rank': 'Banyan Guardian 🌳',
        'desc': 'Amazing! You are a sustainability leader.',
        'score': pct,
      };
    }
    if (pct <= 75) {
      return {
        'rank': 'Green Sapling 🌿',
        'desc': 'Good progress! You\'re making a real difference.',
        'score': pct,
      };
    }
    return {
      'rank': 'Eco-Seedling 🌱',
      'desc': 'You\'re just starting! Let\'s work on basic habits.',
      'score': pct,
    };
  }

  Future<void> _saveAndContinue(BuildContext context) async {
    setState(() => _saving = true);

    final prefs = await SharedPreferences.getInstance();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    // Save locally with SharedPreferences (per user)
    await prefs.setStringList(
      'answers_$uid',
      widget.answers.map((e) => e.toString()).toList(),
    );

    await loadActivity();
    await loadPlace();

    // Upload to Firebase Leaderboard
    await publishToLeaderboard(
      uid: uid,
      carbonScore: liveScore(widget.answers),
      region: place.value?.country ?? 'Unknown',
    );

    if (!context.mounted) return;

    setState(() => _saving = false);

    await loadAboutYou();
    if (!context.mounted) return;
    final navigator = Navigator.of(context);
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => DashboardScreen(answers: widget.answers),
      ),
      (r) => r.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _result;
    final accent = colorNotifier.value;
    final pct = data['score'] as int;
    final totalPoints = computeTotalPoints(widget.answers);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'YOUR CARBON SCORE',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$totalPoints quiz points, where $minQuizPoints is greenest',
                  style: const TextStyle(color: Cozy.muted, fontSize: 14),
                ),
                const SizedBox(height: 12),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: pct.toDouble()),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOut,
                  builder: (_, val, _) => Text(
                    '${val.toInt()}%',
                    style: TextStyle(
                      fontSize: 88,
                      fontWeight: FontWeight.w900,
                      color: accent,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Lower % = More Eco-Friendly',
                  style: TextStyle(color: Cozy.muted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 10,
                  ),
                  decoration: Cozy.box(
                    context,
                    highlight: accent,
                    radius: 30,
                    raised: false,
                  ),
                  child: Text(
                    data['rank'],
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  data['desc'],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Cozy.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 50),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _saving ? null : () => _saveAndContinue(context),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'GO TO DASHBOARD',
                            style: TextStyle(fontSize: 15),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
