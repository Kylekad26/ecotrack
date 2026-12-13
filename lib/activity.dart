/// What the signed-in user has done, day by day. One Firestore document per day
/// (`habits/{uid}/logs/{yyyy-mm-dd}`) holds the actions found in the eco log
/// (`aiActions`) and those ticked on the habits page (`habitActions`).
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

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

/// Adds what the eco log found. Logging the same action twice changes nothing.
Future<void> addLogActions(
  String day,
  Set<String> ids,
  Map<String, Object?> details,
) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  await _logs(uid).doc(day).set({
    ...details,
    'aiActions': FieldValue.arrayUnion(ids.toList()),
    'timestamp': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
  await loadActivity();
}

/// Replaces the habits ticked for [day].
Future<void> setHabitActions(String day, Set<String> ids) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  await _logs(uid).doc(day).set({
    'habitActions': ids.toList(),
    'timestamp': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
  await loadActivity();
}
