import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/activity.dart';
import '../common/cozy.dart';
import '../common/location.dart';
import '../common/navigation.dart';
import '../common/score.dart';
import '../common/theme.dart';

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  bool _myCountry = false;

  // Filtered on the phone, so no extra Firestore index is needed.
  final _rows = FirebaseFirestore.instance
      .collection('leaderboard')
      .orderBy('carbonScore') // lower is better
      .snapshots();

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('Leaderboard'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _rows,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Could not load the leaderboard.',
                style: TextStyle(color: Cozy.muted),
              ),
            );
          }
          if (!snapshot.hasData) {
            return Center(child: CircularProgressIndicator(color: accent));
          }
          final docs = [
            for (final doc in snapshot.data!.docs)
              if (!_myCountry || doc.data()['region'] == place.value?.country)
                doc,
          ];
          final mine = docs.indexWhere((d) => d.id == myUid);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _standing(accent, mine, docs.length),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  backgroundColor: Cozy.surface(context),
                  selectedBackgroundColor: accent,
                  selectedForegroundColor: Colors.white,
                  side: BorderSide(color: Cozy.outline(context), width: 2),
                ),
                segments: const [
                  ButtonSegment(value: false, label: Text('World')),
                  ButtonSegment(value: true, label: Text('My country')),
                ],
                selected: {_myCountry},
                onSelectionChanged: (s) => setState(() => _myCountry = s.first),
              ),
              const SizedBox(height: 14),
              if (docs.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Nobody here yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Cozy.muted),
                  ),
                ),
              for (var i = 0; i < docs.length && i < 50; i++)
                _LeaderboardTile(
                  position: i + 1,
                  data: docs[i].data(),
                  isMe: docs[i].id == myUid,
                  accent: accent,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _standing(Color accent, int mine, int total) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    decoration: Cozy.solid(accent),
    child: Row(
      children: [
        Text(
          mine < 0 ? '—' : '#${mine + 1}',
          style: const TextStyle(
            fontFamily: Cozy.headingFont,
            fontSize: 40,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Text(
            mine < 0
                ? 'You are not listed here.'
                : 'Your place out of $total.\nA lower score ranks higher.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

class _LeaderboardTile extends StatelessWidget {
  final int position;
  final Map<String, dynamic> data;
  final bool isMe;
  final Color accent;

  const _LeaderboardTile({
    required this.position,
    required this.data,
    required this.isMe,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final score = (data['carbonScore'] as num?)?.toInt() ?? 50;
    final title = CarbonService.getAvatarTitle(
      CarbonService.getAvatarLevel(score),
    );
    // Shades of the theme colour only: full for first, lighter for the next two.
    final (fill, ink) = switch (position) {
      1 => (accent, Colors.white),
      2 || 3 => (Cozy.tint(context, accent, 0.30), accent),
      _ => (Cozy.outline(context), Cozy.muted),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: Cozy.box(
        context,
        highlight: isMe ? accent : null,
        radius: 20,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: Cozy.dot(fill),
            child: Text(
              '$position',
              style: TextStyle(fontWeight: FontWeight.bold, color: ink),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${data['displayName'] ?? 'Eco Explorer'}'
                  '${isMe ? ' (you)' : ''}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Cozy.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '$score%',
            style: TextStyle(
              fontFamily: Cozy.headingFont,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// The quiz answers saved on this phone for the signed-in user.
Future<List<int>> savedAnswers() async {
  final prefs = await SharedPreferences.getInstance();
  final uid = FirebaseAuth.instance.currentUser?.uid;
  return [
    for (final a in prefs.getStringList('answers_$uid') ?? const <String>[])
      int.tryParse(a) ?? 0,
  ];
}

Future<void> syncLeaderboard(List<int> answers) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || answers.isEmpty) return;
  await publishToLeaderboard(
    uid: user.uid,
    carbonScore: liveScore(answers),
    region: place.value?.country ?? 'Unknown',
  );
}

// ─── Call this after quiz completes (in _saveAndContinue) ─────────────────────
Future<void> publishToLeaderboard({
  required String uid,
  required int carbonScore,
  required String region,
}) async {
  final level = CarbonService.getAvatarLevel(carbonScore);
  final rank = CarbonService.getAvatarTitle(level);

  final me = await loadPublicName(uid);
  final row = FirebaseFirestore.instance.collection('leaderboard').doc(uid);
  if (!me.listed) {
    await row.delete();
    return;
  }

  await row.set({
    'displayName': me.name,
    'carbonScore': carbonScore,
    'avatarLevel': level,
    'rank': rank,
    'region': region,
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
}

// ─── About Page ───────────────────────────────────────────────────────────────
class LeaderboardNameCard extends StatefulWidget {
  const LeaderboardNameCard({super.key});

  @override
  State<LeaderboardNameCard> createState() => _LeaderboardNameCardState();
}

class _LeaderboardNameCardState extends State<LeaderboardNameCard> {
  final _name = TextEditingController();
  bool _listed = true;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    loadPublicName(uid).then((me) {
      if (!mounted) return;
      setState(() {
        _name.text = me.name;
        _listed = me.listed;
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    await savePublicName(_name.text, listed: _listed);
    var message = 'Saved';
    try {
      await syncLeaderboard(await savedAnswers());
    } catch (e) {
      debugPrint('Could not update the leaderboard: $e');
      message = 'Saved on this phone; the leaderboard could not be updated.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => CozyCard(
    child: Column(
      children: [
        TextField(
          controller: _name,
          maxLength: maxNameLength,
          decoration: const InputDecoration(labelText: 'Name others see'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show me on the leaderboard'),
          value: _listed,
          onChanged: (on) {
            setState(() => _listed = on);
            _save();
          },
        ),
        ElevatedButton(onPressed: _save, child: const Text('Save name')),
      ],
    ),
  );
}

const maxNameLength = 20;

String? get _uid => FirebaseAuth.instance.currentUser?.uid;

/// A neutral name for someone who has not chosen one.
String defaultName(String uid) {
  final tag = uid.codeUnits.fold(0, (h, c) => (h * 31 + c) % 10000);
  return 'Eco friend ${'$tag'.padLeft(4, '0')}';
}

class PublicName {
  final String name;
  final bool listed;
  const PublicName(this.name, this.listed);
}

Future<PublicName> loadPublicName(String uid) async {
  final prefs = await SharedPreferences.getInstance();
  return PublicName(
    prefs.getString('publicName_$uid') ?? defaultName(uid),
    prefs.getBool('listed_$uid') ?? true,
  );
}

Future<void> savePublicName(String name, {required bool listed}) async {
  final uid = _uid;
  if (uid == null) return;
  final prefs = await SharedPreferences.getInstance();
  final clean = name.trim();
  if (clean.isEmpty) {
    await prefs.remove('publicName_$uid');
  } else {
    await prefs.setString(
      'publicName_$uid',
      clean.length > maxNameLength ? clean.substring(0, maxNameLength) : clean,
    );
  }
  await prefs.setBool('listed_$uid', listed);
}
