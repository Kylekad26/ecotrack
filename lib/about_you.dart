/// The unscored questions at the end of the quiz. They do not change the score; they help
/// the tips and the assistant suggest things that are possible for this person.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AboutQuestion {
  final String id;
  final String text;
  final List<String> options;
  const AboutQuestion(this.id, this.text, this.options);
}

const aboutQuestions = [
  AboutQuestion('home', 'Where do you live?', [
    'Own house',
    'Rented house or flat',
    'Hostel or shared room',
  ]),
  AboutQuestion('household', 'How many people share your home?', [
    'Just me',
    '2 to 3',
    '4 or more',
  ]),
  AboutQuestion('vehicle', 'What vehicle do you own?', [
    'None',
    'Bicycle',
    'Two-wheeler',
    'Petrol or diesel car',
    'Electric vehicle',
  ]),
  AboutQuestion('cooking', 'What do you mostly cook with?', [
    'LPG cylinder',
    'Piped gas',
    'Electric or induction',
    'Wood or charcoal',
    'I do not cook',
  ]),
  AboutQuestion('flights', 'Flights in a normal year?', [
    'None',
    '1 or 2',
    '3 or more',
  ]),
  AboutQuestion('goal', 'What matters most to you?', [
    'Saving money',
    'Cleaner air and health',
    'Cutting waste',
    'Helping my community',
  ]),
];

/// Question id to chosen option.
final ValueNotifier<Map<String, String>> aboutYou = ValueNotifier({});

String get _key => 'about_${FirebaseAuth.instance.currentUser?.uid}';

Future<void> loadAboutYou() async {
  final prefs = await SharedPreferences.getInstance();
  aboutYou.value = {
    for (final line in prefs.getStringList(_key) ?? const <String>[])
      if (line.contains('='))
        line.substring(0, line.indexOf('=')): line.substring(
          line.indexOf('=') + 1,
        ),
  };
}

Future<void> saveAboutYou(Map<String, String> answers) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setStringList(_key, [
    for (final e in answers.entries) '${e.key}=${e.value}',
  ]);
  aboutYou.value = answers;
}

/// The answers as short lines for the assistant.
List<String> aboutLines() => [
  for (final q in aboutQuestions)
    if (aboutYou.value[q.id] != null) '${q.text} ${aboutYou.value[q.id]}',
];
