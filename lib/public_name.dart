/// What other people see on the leaderboard. Never derived from the email.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
