import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/score.dart';

// ─── Quiz ─────────────────────────────────────────────────────────────────────
class Question {
  final String text;
  final List<String> options;
  final List<int> points;
  const Question({
    required this.text,
    required this.options,
    required this.points,
  });
}

/// The scored questions.
const List<Question> quizQuestions = [
  Question(
    text: 'How do you usually travel for your daily activities?',
    options: [
      '🚶 Walk or bicycle',
      '🚌 Public transport',
      '🛵 Two-wheeler',
      '🚗 Car (alone)',
    ],
    points: [5, 20, 40, 70],
  ),
  Question(
    text: 'How far do you travel on a normal day?',
    options: [
      '📍 Less than 2 km',
      '📍 2–5 km',
      '📍 5–15 km',
      '📍 More than 15 km',
    ],
    points: [5, 15, 35, 60],
  ),
  Question(
    text: 'How often do you use air conditioning or heating?',
    options: [
      '🌿 Rarely/never',
      '🌡️ 1–2 hours',
      '🌡️ 3–6 hours',
      '❄️ More than 6 hours',
    ],
    points: [10, 30, 55, 80],
  ),
  Question(
    text: 'How much electricity does your household use daily?',
    options: [
      '💡 Very low (lights/fans)',
      '⚡ Moderate',
      '🔌 High (many appliances)',
      '🏭 Very high (AC/electronics)',
    ],
    points: [10, 30, 55, 80],
  ),
  Question(
    text: 'What type of food do you mostly eat?',
    options: [
      '🌱 Mostly plant-based',
      '🥛 Vegetarian with dairy',
      '🍳 Mixed diet',
      '🍗 Meat heavy diet',
    ],
    points: [10, 25, 50, 75],
  ),
  Question(
    text: 'How often do you order food delivery or takeaway?',
    options: [
      '✅ Rarely',
      '📦 1–2 times/week',
      '📦 3–5 times/week',
      '📦 Almost daily',
    ],
    points: [10, 25, 50, 70],
  ),
  Question(
    text: 'How much waste do you generate daily?',
    options: [
      '♻️ Very little (reuse/recycle)',
      '🗑️ Normal household',
      '🗑️ Quite a lot',
      '🗑️ Very high waste',
    ],
    points: [10, 30, 55, 75],
  ),
  Question(
    text: 'How often do you recycle or separate waste?',
    options: ['✅ Always', '🔄 Often', '🔄 Sometimes', '❌ Rarely/never'],
    points: [5, 20, 40, 70],
  ),
  Question(
    text: 'How long are your daily showers?',
    options: [
      '🚿 Less than 5 min',
      '🚿 5–10 min',
      '🚿 10–20 min',
      '🚿 More than 20 min',
    ],
    points: [5, 20, 40, 65],
  ),
  Question(
    text: 'How often do you switch off lights/appliances when not in use?',
    options: ['✅ Always', '💡 Often', '💡 Sometimes', '❌ Rarely'],
    points: [5, 20, 40, 70],
  ),
  Question(
    text: 'How many electronic devices do you actively use daily?',
    options: ['📱 1 device', '💻 2 devices', '🖥️ 3–4 devices', '📺 5 or more'],
    points: [10, 25, 45, 70],
  ),
  Question(
    text: 'How often do you buy new clothes or products?',
    options: [
      '✅ Rarely (when needed)',
      '🛍️ Occasionally',
      '🛍️ Frequently',
      '🛍️ Very frequently',
    ],
    points: [10, 25, 50, 75],
  ),
  Question(
    text: 'How often do you use reusable bags or bottles?',
    options: ['✅ Always', '👜 Often', '👜 Sometimes', '❌ Rarely'],
    points: [5, 20, 40, 70],
  ),
  Question(
    text: 'How much packaged or processed food do you consume?',
    options: ['🌿 Very little', '📦 Moderate', '📦 High', '📦 Very high'],
    points: [10, 30, 55, 75],
  ),
  Question(
    text:
        'How often do you use eco-friendly habits (saving water, reducing plastic)?',
    options: ['✅ Always', '🌿 Often', '🌿 Sometimes', '❌ Rarely'],
    points: [5, 20, 40, 70],
  ),
];

// ─── Score Helpers ────────────────────────────────────────────────────────────
int computeTotalPoints(List<int> answerIndices) {
  int total = 0;
  for (int i = 0; i < answerIndices.length; i++) {
    final q = quizQuestions[i];
    total += q.points[answerIndices[i]];
  }
  return total;
}

/// The most points the quiz can give: the sum of each question's highest.
const maxQuizPoints = 1075;

/// The fewest points the quiz can give: every greenest answer.
final int minQuizPoints = quizQuestions.fold(
  0,
  (total, q) => total + q.points.reduce((a, b) => a < b ? a : b),
);

/// The quiz score, 0 (all greenest) to 100 (all worst). See score.dart.
int computePercentage(List<int> answerIndices) =>
    percentageForPoints(computeTotalPoints(answerIndices));

int percentageForPoints(int total) =>
    quizScore(total, min: minQuizPoints, max: maxQuizPoints);

String buildQuizSummary(List<int> answers) {
  if (answers.isEmpty) return 'No quiz data available.';
  final questions = quizQuestions;
  final buffer = StringBuffer();
  final pct = computePercentage(answers);
  final totalPts = computeTotalPoints(answers);
  buffer.writeln('QUIZ RESULTS SUMMARY:');
  buffer.writeln(
    'Total carbon score: $totalPts / $maxQuizPoints points ($pct%) — lower is more eco-friendly.',
  );
  buffer.writeln('');
  buffer.writeln('Detailed answers:');
  for (int i = 0; i < answers.length && i < questions.length; i++) {
    final q = questions[i];
    final chosenOption = q.options[answers[i]]
        .replaceAll(RegExp(r'[^\x00-\x7F]'), '')
        .trim();
    final pts = q.points[answers[i]];
    buffer.writeln('Q${i + 1}. ${q.text}');
    buffer.writeln('   Answer: $chosenOption ($pts pts)');
  }
  return buffer.toString();
}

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
