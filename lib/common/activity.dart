/// What the signed-in user has done, day by day. One Firestore document per day
/// (`habits/{uid}/logs/{yyyy-mm-dd}`) holds them in `habitActions`. Older
/// documents may also have `aiActions`, which are read too.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../quiz/questions.dart';
import 'score.dart';

/// Day key to action ids. Screens that show the score listen to this.
final ValueNotifier<Map<String, Set<String>>> activity = ValueNotifier({});

CollectionReference<Map<String, dynamic>> _logs(String uid) =>
    FirebaseFirestore.instance.collection('habits').doc(uid).collection('logs');

Set<String> _ids(Object? value) =>
    value is List ? value.whereType<String>().toSet() : {};

Future<void> loadActivity() async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  try {
    final logs = await _logs(
      uid,
    ).orderBy('timestamp', descending: true).limit(366).get();
    final days = <String, Set<String>>{};
    for (final doc in logs.docs) {
      final ids = {
        ..._ids(doc.data()['aiActions']),
        ..._ids(doc.data()['habitActions']),
      };
      if (ids.isNotEmpty) days[doc.id] = ids;
    }
    activity.value = days;
  } catch (e) {
    debugPrint('Could not load activity: $e');
  }
}

/// Replaces what was done on [day]. The screen updates before the write ends.
Future<void> setDayActions(String day, Set<String> ids) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  final before = activity.value;
  activity.value = {...before, day: ids}..removeWhere((_, v) => v.isEmpty);
  try {
    await _logs(uid).doc(day).set({
      'habitActions': ids.toList(),
      'aiActions': <String>[],
      'timestamp': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  } catch (e) {
    activity.value = before;
    rethrow;
  }
}

/// The score shown everywhere: the quiz plus the last week's actions.
int liveScore(List<int> answers) =>
    scoreOn(computePercentage(answers), activity.value, DateTime.now());
