/// One place to record a day: tap what you did, or describe it and let the AI
/// tick the boxes.
library;

import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../common/activity.dart';
import '../common/ai.dart';
import '../common/cozy.dart';
import '../common/navigation.dart';
import '../common/score.dart';
import '../common/theme.dart';
import '../menu/leaderboard_page.dart';
import 'challenges.dart';

const _icons = {
  'walk_cycle': Icons.directions_walk_rounded,
  'public_transport': Icons.directions_bus_rounded,
  'plant_meal': Icons.eco_rounded,
  'no_ac': Icons.air_rounded,
  'lights_off': Icons.lightbulb_outline_rounded,
  'short_shower': Icons.shower_rounded,
  'reusable': Icons.shopping_bag_outlined,
  'segregate': Icons.delete_sweep_rounded,
  'no_delivery': Icons.soup_kitchen_rounded,
  'mindful_purchase': Icons.remove_shopping_cart_outlined,
  'drove_alone': Icons.directions_car_rounded,
  'flight': Icons.flight_rounded,
  'meat_heavy': Icons.kebab_dining_rounded,
  'delivery': Icons.delivery_dining_rounded,
  'long_ac': Icons.ac_unit_rounded,
  'wasted': Icons.delete_rounded,
  'new_stuff': Icons.shopping_cart_rounded,
};

class TrackPage extends StatefulWidget {
  final List<int> answers;
  const TrackPage({super.key, required this.answers});

  @override
  State<TrackPage> createState() => _TrackPageState();
}

class _TrackPageState extends State<TrackPage> {
  final _note = TextEditingController();
  late DateTime _day = _today;
  bool _reading = false;
  bool _showAll = false;
  String? _summary;

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Set<String> _actionsOn(DateTime day) => activity.value[dayKey(day)] ?? {};

  Future<void> _save(Set<String> ids) async {
    try {
      await setDayActions(dayKey(_day), ids);
      await syncLeaderboard(widget.answers);
    } catch (e) {
      debugPrint('Could not save the day: $e');
      _say('Could not save. Check your connection.');
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _read() async {
    final text = _note.text.trim();
    if (text.isEmpty || _reading) return;
    if (!aiAvailable) {
      _say('Reading notes needs a GEMINI_API_KEY. Tap the boxes instead.');
      return;
    }
    setState(() {
      _reading = true;
      _summary = null;
    });
    try {
      final reply = await askGemini({
        'contents': [
          {
            'parts': [
              {'text': logInstructions(text)},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0,
          'responseMimeType': 'application/json',
        },
      });
      if (reply == null) throw Exception('no reply');
      final parsed =
          jsonDecode(
                reply.text
                    .replaceAll('```json', '')
                    .replaceAll('```', '')
                    .trim(),
              )
              as Map<String, dynamic>;
      final found = <String>{
        for (final id in parsed['actions'] as List<dynamic>? ?? [])
          if (actionById('$id') != null) '$id',
      };
      await _save({..._actionsOn(_day), ...found});
      _note.clear();
      if (mounted) {
        setState(
          () => _summary = found.isEmpty
              ? 'I could not match that to any action. Try tapping instead.'
              : parsed['summary'] as String? ?? 'Ticked what I found.',
        );
      }
    } catch (e) {
      debugPrint('Could not read the note: $e');
      _say('The AI is busy. Tap the boxes instead.');
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    return Scaffold(
      appBar: AppBar(leading: const MenuButton(), title: const Text('Track')),
      body: ListenableBuilder(
        listenable: activity,
        builder: (context, _) {
          if (FirebaseAuth.instance.currentUser == null) {
            return const Center(child: Text('Sign in to track your days.'));
          }
          final done = _actionsOn(_day);
          final yesterday = _actionsOn(
            DateTime(_day.year, _day.month, _day.day - 1),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            children: [
              _week(accent),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Or just describe it: "Took the metro, veg lunch"',
                  suffixIcon: _reading
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          tooltip: 'Tick from my note',
                          icon: Icon(Icons.auto_awesome_rounded, color: accent),
                          onPressed: _read,
                        ),
                ),
              ),
              if (_summary != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _summary!,
                    style: const TextStyle(color: Cozy.muted),
                  ),
                ),
              const SizedBox(height: 12),
              const ChallengeCard(),
              if (done.isEmpty && yesterday.isNotEmpty) ...[
                const SizedBox(height: 12),
                Center(
                  child: ActionChip(
                    avatar: const Icon(Icons.replay_rounded, size: 18),
                    label: const Text('Same as the day before'),
                    shape: const StadiumBorder(),
                    onPressed: () => _save(yesterday),
                  ),
                ),
              ],
              _group('Good for the planet', done, green: true),
              _group('Higher carbon', done, green: false),
              Center(
                child: TextButton.icon(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  icon: Icon(
                    _showAll
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                  ),
                  label: Text(_showAll ? 'Show fewer' : 'More actions'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// This week, Monday to Sunday. Days still to come cannot be chosen.
  Widget _week(Color accent) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final today = _today;
    return Padding(
      // Room for the raised edge under each day.
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: () {
                final day = DateTime(
                  today.year,
                  today.month,
                  today.day - (today.weekday - 1) + i,
                );
                final chosen = day == _day;
                final future = day.isAfter(today);
                final edge = chosen
                    ? Cozy.darken(accent)
                    : Cozy.outline(context);
                return GestureDetector(
                  onTap: future
                      ? null
                      : () => setState(() {
                          _day = day;
                          _summary = null;
                        }),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: chosen ? accent : Cozy.surface(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: edge, width: 2),
                      boxShadow: Cozy.lip(edge, 3),
                    ),
                    child: Column(
                      children: [
                        Text(
                          names[i],
                          style: TextStyle(
                            fontSize: 12,
                            color: chosen ? Colors.white : Cozy.muted,
                          ),
                        ),
                        Text(
                          '${day.day}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: chosen
                                ? Colors.white
                                : (future ? Cozy.outline(context) : null),
                          ),
                        ),
                        Icon(
                          Icons.circle,
                          size: 6,
                          color: _actionsOn(day).isEmpty
                              ? Colors.transparent
                              : (chosen ? Colors.white : accent),
                        ),
                      ],
                    ),
                  ),
                );
              }(),
            ),
        ],
      ),
    );
  }

  /// The big movers, plus anything already ticked or needed for this week's
  /// challenge, so a short list never hides them.
  bool _listed(EcoAction a, Set<String> done) =>
      _showAll ||
      a.change.abs() >= 2 ||
      done.contains(a.id) ||
      challengeFor(_day).actions.contains(a.id);

  Widget _group(String title, Set<String> done, {required bool green}) {
    final color = green ? colorNotifier.value : const Color(0xFFB0524A);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 18),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 10,
          children: [
            for (final a in ecoActions.where(
              (a) => (a.change < 0) == green && _listed(a, done),
            ))
              FilterChip(
                showCheckmark: false,
                selected: done.contains(a.id),
                avatar: Icon(
                  done.contains(a.id) ? Icons.check_rounded : _icons[a.id],
                  size: 18,
                  color: done.contains(a.id) ? Colors.white : color,
                ),
                label: Text(
                  '${a.label}  ${a.change > 0 ? '+' : ''}${a.change}',
                  style: TextStyle(
                    fontSize: 12,
                    color: done.contains(a.id) ? Colors.white : null,
                  ),
                ),
                backgroundColor: Cozy.surface(context),
                selectedColor: color,
                side: BorderSide(
                  color: done.contains(a.id)
                      ? Cozy.darken(color)
                      : Cozy.outline(context),
                  width: 2,
                ),
                shape: const StadiumBorder(),
                onSelected: (on) =>
                    _save(on ? {...done, a.id} : ({...done}..remove(a.id))),
              ),
          ],
        ),
      ],
    );
  }
}
