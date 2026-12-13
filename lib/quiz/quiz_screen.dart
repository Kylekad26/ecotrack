import 'package:flutter/material.dart';
import '../common/cozy.dart';
import '../common/theme.dart';
import '../menu/info_pages.dart';
import 'questions.dart';
import 'result_screen.dart';

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen>
    with SingleTickerProviderStateMixin {
  int idx = 0;
  final List<int> ans = [];
  Map<String, String> _about = {};

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _animCtrl.forward();
    // Keeps earlier choices for anything skipped on a retake.
    loadAboutYou().then((_) => _about = {...aboutYou.value, ..._about});
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  int get _total => quizQuestions.length + aboutQuestions.length;

  /// [i] is the chosen option, or null for a skipped optional question.
  Future<void> _onAnswer(int? i) async {
    if (_animCtrl.isAnimating) return;
    await _animCtrl.reverse();
    if (!mounted) return;
    if (idx < quizQuestions.length) {
      ans.add(i!);
    } else if (i != null) {
      final q = aboutQuestions[idx - quizQuestions.length];
      _about[q.id] = q.options[i];
    }
    if (idx < _total - 1) {
      setState(() => idx++);
      _animCtrl.forward();
      return;
    }
    await saveAboutYou(_about);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => ResultScreen(answers: ans)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final extra = idx < quizQuestions.length
        ? null
        : aboutQuestions[idx - quizQuestions.length];
    final text = extra?.text ?? quizQuestions[idx].text;
    final options = extra?.options ?? quizQuestions[idx].options;
    final progress = (idx + 1) / _total;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Eco Assessment'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${idx + 1} / $_total',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            height: 6,
            decoration: BoxDecoration(
              color: Cozy.tint(context, accent, 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: progress,
              child: Container(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          Expanded(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: Cozy.box(
                        context,
                        highlight: accent,
                        radius: 20,
                        raised: false,
                      ),
                      child: Text(
                        extra == null
                            ? 'Question ${idx + 1}'
                            : 'About you · optional',
                        style: TextStyle(
                          fontSize: 12,
                          color: accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      text,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (extra == null)
                      SourceNote(questionSources[idx])
                    else
                      const Text(
                        'Does not change your score. Stays on this phone and '
                        'is sent to the AI when you chat.',
                        style: TextStyle(fontSize: 12, color: Cozy.muted),
                      ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.separated(
                        itemCount: options.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) => _OptionTile(
                          label: options[i],
                          number: i + 1,
                          accent: accent,
                          onTap: () => _onAnswer(i),
                        ),
                      ),
                    ),
                    if (extra != null)
                      Center(
                        child: TextButton(
                          onPressed: () => _onAnswer(null),
                          child: const Text('Skip'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String label;
  final int number;
  final Color accent;
  final VoidCallback onTap;
  const _OptionTile({
    required this.label,
    required this.number,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.92, end: 1.0),
      duration: const Duration(milliseconds: 400),
      curve: Curves.elasticOut,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            decoration: Cozy.box(context, radius: 24),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: Cozy.dot(
                    Cozy.bubbles[(number - 1) % Cozy.bubbles.length].$1,
                  ),
                  child: Center(
                    child: Text(
                      '$number',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(label, style: const TextStyle(fontSize: 15)),
                ),
                Icon(Icons.arrow_forward_ios_rounded, size: 14, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
