/// A daily notification, scheduled by Android code in this app
/// (`ReminderReceiver.kt`).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widgets/cozy.dart';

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
