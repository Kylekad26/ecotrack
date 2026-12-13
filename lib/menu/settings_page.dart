import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/activity.dart';
import '../common/cozy.dart';
import '../common/location.dart';
import '../common/navigation.dart';
import '../common/theme.dart';
import '../quiz/questions.dart';
import 'leaderboard_page.dart';

// ─── Settings Page ────────────────────────────────────────────────────────────
/// Forgets this user's answers on this phone and returns to the sign-in page.
Future<void> signOut(BuildContext context) async {
  final root = Navigator.of(context, rootNavigator: true);
  final prefs = await SharedPreferences.getInstance();
  final uid = FirebaseAuth.instance.currentUser?.uid;
  await prefs.remove('answers_$uid');
  activity.value = {};
  place.value = null;
  aboutYou.value = {};
  root.popUntil((r) => r.isFirst);
  await FirebaseAuth.instance.signOut();
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sectionLabel('Appearance'),
          Card(
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeNotifier,
              builder: (_, mode, _) => SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                secondary: Icon(
                  mode == ThemeMode.dark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                ),
                title: const Text('Dark Mode'),
                subtitle: Text(
                  mode == ThemeMode.dark
                      ? 'Currently using dark theme'
                      : 'Currently using light theme',
                  style: const TextStyle(fontSize: 12),
                ),
                value: mode == ThemeMode.dark,
                onChanged: (v) =>
                    themeNotifier.value = v ? ThemeMode.dark : ThemeMode.light,
              ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionLabel('Theme'),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (final (name, color) in appPalettes)
                        _colorDot(color, name),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionLabel('Leaderboard'),
          const LeaderboardNameCard(),
          const SizedBox(height: 24),
          _sectionLabel('Reminder'),
          const ReminderTile(),
          const SizedBox(height: 24),
          _sectionLabel('Where you live'),
          Card(
            child: ValueListenableBuilder<Place?>(
              valueListenable: place,
              builder: (context, where, _) => ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(where?.toString() ?? 'Not set'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () async {
                  await askPlace(context);
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionLabel('Account'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Sign out'),
              subtitle: const Text(
                'Clears your quiz from this phone',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () => signOut(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 4),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        color: Cozy.muted,
        letterSpacing: 1.2,
      ),
    ),
  );

  Widget _colorDot(Color color, String label) => GestureDetector(
    onTap: () => colorNotifier.value = color,
    child: Column(
      children: [
        ValueListenableBuilder<Color>(
          valueListenable: colorNotifier,
          builder: (_, current, _) => DottedRing(
            color: current == color ? color : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,

                boxShadow: Cozy.lip(Cozy.darken(color)),
              ),
              child: current == color
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 20,
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    ),
  );
}

const _channel = MethodChannel('ecotrack/reminder');

/// The chosen time, or null when the reminder is off.
final ValueNotifier<TimeOfDay?> reminderTime = ValueNotifier(null);

Future<void> loadReminder() async {
  final prefs = await SharedPreferences.getInstance();
  final minutes = prefs.getInt('reminderMinutes');
  reminderTime.value = minutes == null
      ? null
      : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
}

/// False if Android would not allow notifications.
Future<bool> setReminder(TimeOfDay time) async {
  final allowed = await _channel.invokeMethod<bool>('set', {
    'hour': time.hour,
    'minute': time.minute,
  });
  if (allowed != true) return false;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt('reminderMinutes', time.hour * 60 + time.minute);
  reminderTime.value = time;
  return true;
}

Future<void> cancelReminder() async {
  await _channel.invokeMethod<void>('cancel');
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('reminderMinutes');
  reminderTime.value = null;
}

class ReminderTile extends StatelessWidget {
  const ReminderTile({super.key});

  Future<void> _pick(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final time = await showTimePicker(
      context: context,
      initialTime: reminderTime.value ?? const TimeOfDay(hour: 20, minute: 0),
    );
    if (time == null) return;
    if (!await setReminder(time)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Allow notifications for EcoTrack in phone settings.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: reminderTime,
    builder: (context, time, _) => Card(
      child: SwitchListTile(
        secondary: const Icon(Icons.notifications_rounded),
        title: const Text('Daily reminder'),
        subtitle: Text(
          time == null
              ? 'Off'
              : 'Around ${time.format(context)}. Tap to change the time.',
          style: const TextStyle(fontSize: 12, color: Cozy.muted),
        ),
        value: time != null,
        onChanged: (on) => on ? _pick(context) : cancelReminder(),
      ),
    ),
  );
}
