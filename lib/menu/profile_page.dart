import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/activity.dart';
import '../common/cozy.dart';
import '../common/location.dart';
import '../common/navigation.dart';
import '../common/score.dart';
import '../common/theme.dart';
import '../track/challenges.dart';

// ─── Profile Page ─────────────────────────────────────────────────────────────
class ProfilePage extends StatelessWidget {
  final int ecoPoints;
  final int streak;
  final int score;
  const ProfilePage({
    super.key,
    required this.ecoPoints,
    required this.streak,
    required this.score,
  });

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final user = FirebaseAuth.instance.currentUser;
    final level = CarbonService.getAvatarLevel(score);
    final title = CarbonService.getAvatarTitle(level);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('My Profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Column(
              children: [
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent, width: 3),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/profile.png',
                      fit: BoxFit.cover,
                      width: 90,
                      height: 90,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user?.email?.split('@')[0] ?? 'Eco Explorer',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                if (user?.email != null)
                  Text(
                    user!.email!,
                    style: const TextStyle(color: Cozy.muted, fontSize: 13),
                  ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: Cozy.box(
                    context,
                    highlight: accent,
                    radius: 20,
                    raised: false,
                  ),
                  child: Text(
                    title,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  value: '$ecoPoints',
                  label: 'Eco Points',
                  icon: Icons.stars_rounded,
                  accent: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  value: '$streak days',
                  label: 'Current Streak',
                  icon: Icons.local_fire_department_rounded,
                  accent: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  value: '${challengesWon(activity.value, DateTime.now())}',
                  label: 'Challenges won',
                  icon: Icons.emoji_events_rounded,
                  accent: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  value: 'Lv $level',
                  label: 'Avatar Level',
                  icon: Icons.emoji_nature_rounded,
                  accent: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const Text(
            'Achievements',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _AchievementTile(
            icon: Icons.quiz_rounded,
            title: 'First Assessment',
            desc: 'Completed your first eco quiz',
            unlocked: true,
            accent: accent,
            isDark: isDark,
          ),
          _AchievementTile(
            icon: Icons.emoji_events_rounded,
            title: 'Challenge winner',
            desc: 'Finished a weekly challenge',
            unlocked: challengesWon(activity.value, DateTime.now()) > 0,
            accent: accent,
            isDark: isDark,
          ),
          _AchievementTile(
            icon: Icons.local_fire_department_rounded,
            title: '5-Day Streak',
            desc: 'Logged or ticked actions 5 days in a row',
            unlocked: streak >= 5,
            accent: accent,
            isDark: isDark,
          ),
          _AchievementTile(
            icon: Icons.eco_rounded,
            title: 'Green Sapling',
            desc: 'Score below 75% carbon',
            unlocked: score <= 75,
            accent: accent,
            isDark: isDark,
          ),
          _AchievementTile(
            icon: Icons.public_rounded,
            title: 'Earth Warrior',
            desc: 'Score below 25% — elite!',
            unlocked: level == 4,
            accent: accent,
            isDark: isDark,
          ),
          const SizedBox(height: 28),
          const Text(
            'Account',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.email_outlined, color: accent),
                  title: const Text('Email'),
                  subtitle: Text(user?.email ?? 'Not signed in'),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    'Log Out',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () async {
                    final prefs = await SharedPreferences.getInstance();
                    final uid = FirebaseAuth.instance.currentUser?.uid;
                    if (uid != null) {
                      await prefs.remove('answers_$uid');
                    }

                    activity.value = {};
                    place.value = null;
                    await FirebaseAuth.instance.signOut();

                    if (!context.mounted) return;
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color accent;
  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Cozy.box(context, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Cozy.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String desc;
  final bool unlocked;
  final Color accent;
  final bool isDark;
  const _AchievementTile({
    required this.icon,
    required this.title,
    required this.desc,
    required this.unlocked,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: Cozy.box(
        context,
        highlight: unlocked ? accent : null,
        radius: 20,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: Cozy.dot(
              Cozy.tint(context, unlocked ? accent : Cozy.muted, 0.2),
            ),
            child: Icon(icon, size: 22, color: unlocked ? accent : Cozy.muted),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: unlocked ? null : Cozy.muted,
                  ),
                ),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 12,
                    color: unlocked ? Cozy.muted : Cozy.muted,
                  ),
                ),
              ],
            ),
          ),
          if (unlocked)
            Icon(Icons.check_circle_rounded, color: accent, size: 20)
          else
            Icon(Icons.lock_outline_rounded, color: Cozy.muted, size: 18),
        ],
      ),
    );
  }
}
