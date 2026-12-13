import 'package:flutter/material.dart';
import '../common/cozy.dart';
import '../common/navigation.dart';
import '../common/score.dart';
import '../common/theme.dart';

// ─── Avatar Page ──────────────────────────────────────────────────────────────
class AvatarPage extends StatelessWidget {
  final int score;
  const AvatarPage({super.key, required this.score});

  // ── picks the right asset image, falls back to icon if missing ──────────
  Widget _buildAvatarImage(int level, Color accent, IconData icon) {
    final imagePath = level == 4
        ? 'assets/images/avatar3.png'
        : level == 3
        ? 'assets/images/avatar2.png'
        : level >= 2
        ? 'assets/images/avatar1.png'
        : null;

    if (imagePath != null) {
      return ClipOval(
        child: Image.asset(
          imagePath,
          width: 90,
          height: 90,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Icon(icon, size: 70, color: accent),
        ),
      );
    }
    return Icon(icon, size: 70, color: accent);
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final level = CarbonService.getAvatarLevel(score);
    final title = CarbonService.getAvatarTitle(level);
    final icon = CarbonService.getAvatarIcon(level);
    final levels = [
      {
        'level': 1,
        'title': 'Eco Seedling 🌱',
        'icon': Icons.grass_rounded,
        'range': '>75%',
      },
      {
        'level': 2,
        'title': 'Green Sapling 🌿',
        'icon': Icons.eco_rounded,
        'range': '51–75%',
      },
      {
        'level': 3,
        'title': 'Banyan Guardian 🌳',
        'icon': Icons.park_rounded,
        'range': '26–50%',
      },
      {
        'level': 4,
        'title': 'Earth Warrior 🌍',
        'icon': Icons.public_rounded,
        'range': '≤25%',
      },
    ];

    return Scaffold(
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('My Eco Avatar'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.5, end: 1.0),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.elasticOut,
                  builder: (_, scale, _) => Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Cozy.surface(context),
                        border: Border.all(color: accent, width: 5),
                        boxShadow: Cozy.lip(Cozy.darken(accent), 6),
                      ),
                      // ── avatar image with icon fallback ───────────────
                      child: _buildAvatarImage(level, accent, icon),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Level $level / 4',
                  style: const TextStyle(color: Cozy.muted, fontSize: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            'All Levels',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...levels.map((l) {
            final lv = l['level'] as int;
            final isUnlocked = lv <= level;
            final isCurrent = lv == level;

            // ── level icon: use avatar image if unlocked ───────────────
            final levelIcon = l['icon'] as IconData;
            final levelImagePath = lv == 4
                ? 'assets/images/avatar3.png'
                : lv == 3
                ? 'assets/images/avatar2.png'
                : lv == 2
                ? 'assets/images/avatar1.png'
                : null;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: Cozy.box(
                context,
                highlight: isCurrent ? accent : null,
                radius: 20,
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: Cozy.dot(
                      Cozy.tint(
                        context,
                        isUnlocked ? accent : Cozy.muted,
                        0.18,
                      ),
                    ),
                    // ── use image in level list if available ───────────
                    child: levelImagePath != null && isUnlocked
                        ? ClipOval(
                            child: Image.asset(
                              levelImagePath,
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  Icon(levelIcon, size: 26, color: accent),
                            ),
                          )
                        : Icon(
                            levelIcon,
                            size: 26,
                            color: isUnlocked ? accent : Cozy.muted,
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l['title'] as String,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: isUnlocked ? null : Cozy.muted,
                          ),
                        ),
                        Text(
                          '${l['range']} carbon score',
                          style: const TextStyle(
                            color: Cozy.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isCurrent)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Cozy.tint(context, accent, 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'CURRENT',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: accent,
                          letterSpacing: 0.8,
                        ),
                      ),
                    )
                  else if (!isUnlocked)
                    Icon(
                      Icons.lock_outline_rounded,
                      color: Cozy.muted,
                      size: 20,
                    ),
                  if (isUnlocked && !isCurrent)
                    Icon(Icons.check_circle_rounded, color: accent, size: 20),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
