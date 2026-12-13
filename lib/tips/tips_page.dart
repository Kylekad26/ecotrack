import 'package:flutter/material.dart';
import '../chat/chat_page.dart';
import '../common/cozy.dart';
import '../common/location.dart';
import '../common/theme.dart';
import '../track/challenges.dart';

// ─── Suggestions Page ─────────────────────────────────────────────────────────
class SuggestionsPage extends StatefulWidget {
  final List<int> answers;

  /// Opens the Track tab.
  const SuggestionsPage({super.key, required this.answers});

  @override
  State<SuggestionsPage> createState() => _SuggestionsPageState();
}

class _SuggestionsPageState extends State<SuggestionsPage> {
  bool showTips = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => showTips = true);
    });
  }

  void _showGuide(String title, String subtitle, List<String> steps) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _GuideSheet(title: title, subtitle: subtitle, steps: steps),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const ChallengeCard(),
        const SizedBox(height: 28),
        const Text(
          'Personalised Action Plans',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tap a card to see how to start',
          style: TextStyle(color: Cozy.muted, fontSize: 13),
        ),
        const SizedBox(height: 16),
        AnimatedOpacity(
          opacity: showTips ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 800),
          child: Column(
            children: [
              if (place.value?.inIndia ?? false)
                _actionCard(
                  'PM Surya Ghar rooftop solar',
                  'Central subsidy for home solar panels.',
                  Icons.solar_power_rounded,
                  () => _showGuide(
                    'Switch to Rooftop Solar',
                    'PM Surya Ghar: Muft Bijli Yojana',
                    [
                      'Check your last 6 months\' electricity bills.',
                      'Apply on pmsuryaghar.gov.in, the national portal.',
                      'Choose a registered vendor in your city.',
                      'Confirm the current subsidy on the portal first.',
                    ],
                  ),
                )
              else
                _actionCard(
                  'Home energy check',
                  'Find what uses the most power.',
                  Icons.solar_power_rounded,
                  () => _showGuide(
                    'Cut Home Energy',
                    'Start with the big users',
                    [
                      'Compare your last few electricity bills.',
                      'Set cooling a degree or two higher, or heating lower.',
                      'Switch off devices at the plug when not in use.',
                      'Ask your supplier about renewable or solar options.',
                    ],
                  ),
                ),
              _actionCard(
                'Waste Segregation Pro',
                'Keep wet and dry waste apart.',
                Icons.delete_sweep_rounded,
                () => _showGuide(
                  'Sort Waste at Home',
                  'Check your city\'s bin colours and rules',
                  [
                    'Keep wet (food) and dry (recyclable) waste apart.',
                    'Wash plastic milk packets before recycling.',
                    'Start a balcony compost unit for fruit peels.',
                    'Hand over E-waste only to authorised collectors.',
                  ],
                ),
              ),
              _actionCard(
                'Cleaner commute',
                'Walk, cycle, share or ride transit.',
                Icons.electric_rickshaw_rounded,
                () => _showGuide('Greener Travel', 'One swap at a time', [
                  'Walk or cycle for trips under 2 km.',
                  'Try public transport for one regular journey.',
                  'Share rides with colleagues or neighbours.',
                  'If buying a vehicle, compare electric options.',
                ]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionCard(
    String title,
    String sub,
    IconData icon,
    VoidCallback onTap,
  ) {
    final accent = colorNotifier.value;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: Cozy.box(context, radius: 24),
        child: Row(
          children: [
            CozyBubble(
              icon,
              icon == Icons.solar_power_rounded
                  ? 3
                  : (title.startsWith('Waste') ? 1 : 0),
              size: 50,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(fontSize: 13, color: Cozy.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: accent),
          ],
        ),
      ),
    );
  }
}

class _GuideSheet extends StatelessWidget {
  final String title, subtitle;
  final List<String> steps;
  const _GuideSheet({
    required this.title,
    required this.subtitle,
    required this.steps,
  });

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Cozy.muted,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: Cozy.muted, fontSize: 14),
          ),
          const Divider(height: 36),
          const Text(
            'STEP-BY-STEP PLAN',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              fontSize: 11,
              color: Cozy.muted,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              itemCount: steps.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, i) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── gradient step number circle ────────────────────────
                  Container(
                    width: 28,
                    height: 28,
                    decoration: Cozy.dot(accent),
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      steps[i],
                      style: const TextStyle(fontSize: 15, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: CozyButton(
              text: 'Find local help',
              icon: Icons.travel_explore_rounded,
              color: accent,
              onTap: () {
                Navigator.pop(context);
                chatQuestion.value =
                    'Find local projects or services near me for: $title';
              },
            ),
          ),
        ],
      ),
    );
  }
}
