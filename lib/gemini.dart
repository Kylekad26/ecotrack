/// Calls to Gemini. Models are tried in order, so one running out of quota does
/// not switch the AI features off.
library;

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

const geminiKey = String.fromEnvironment('GEMINI_API_KEY');

/// Address of the server in `server/`, which holds the key. Used when set.
const geminiProxy = String.fromEnvironment('GEMINI_PROXY_URL');

bool get aiAvailable => geminiProxy.isNotEmpty || geminiKey.isNotEmpty;

Uri _endpoint(String model) {
  final path = '/v1beta/models/$model:generateContent';
  return geminiProxy.isEmpty
      ? Uri.https('generativelanguage.googleapis.com', path)
      : Uri.parse('${geminiProxy.replaceAll(RegExp(r'/+$'), '')}$path');
}

Future<Map<String, String>> _headers() async => {
  'Content-Type': 'application/json',
  if (geminiProxy.isEmpty)
    'x-goog-api-key': geminiKey
  else
    'Authorization':
        'Bearer ${await FirebaseAuth.instance.currentUser?.getIdToken()}',
};

const _models = [
  'gemini-2.5-flash',
  'gemini-flash-latest',
  'gemini-2.5-flash-lite',
];

class WebLink {
  final String title;
  final String url;
  const WebLink(this.title, this.url);
}

class GeminiReply {
  final String text;

  /// Pages Google Search returned for this answer. Taken from the search
  /// metadata, never from the model's own text, which can invent addresses.
  final List<WebLink> links;

  /// What was searched for, so the user can run the same search.
  final List<String> searches;

  const GeminiReply(this.text, this.links, this.searches);
}

/// Null if the response holds no text.
GeminiReply? readReply(Map<String, dynamic> data) {
  final candidates = data['candidates'] as List?;
  if (candidates == null || candidates.isEmpty) return null;
  final candidate = candidates.first as Map<String, dynamic>;
  final parts = candidate['content']?['parts'] as List?;
  final text = [
    for (final part in parts ?? const []) part['text'] as String? ?? '',
  ].join().replaceAll('<bos>', '').trim();
  if (text.isEmpty) return null;

  final grounding = candidate['groundingMetadata'] as Map<String, dynamic>?;
  final links = <String, WebLink>{};
  for (final chunk in grounding?['groundingChunks'] as List? ?? const []) {
    final web = chunk['web'];
    final url = web?['uri'] as String?;
    if (url == null || !url.startsWith('https://')) continue;
    final title = web['title'] as String? ?? 'Web page';
    links.putIfAbsent(title, () => WebLink(title, url));
  }
  return GeminiReply(text, links.values.take(5).toList(), [
    for (final q in grounding?['webSearchQueries'] as List? ?? const []) '$q',
  ]);
}

/// [body] is a `generateContent` request. With [search], Gemini may look things
/// up on Google; if no model can, it answers without searching.
Future<GeminiReply?> askGemini(
  Map<String, Object?> body, {
  bool search = false,
}) async {
  for (final withSearch in search ? [true, false] : [false]) {
    final payload = jsonEncode({
      ...body,
      if (withSearch)
        'tools': [
          {'google_search': <String, Object?>{}},
        ],
    });
    for (final model in _models) {
      try {
        final res = await http
            .post(_endpoint(model), headers: await _headers(), body: payload)
            .timeout(const Duration(seconds: 60));
        debugPrint('Gemini $model: ${res.statusCode}');
        if (res.statusCode != 200) continue;
        final reply = readReply(jsonDecode(res.body) as Map<String, dynamic>);
        if (reply != null) return reply;
      } catch (e) {
        debugPrint('Gemini $model failed');
      }
    }
  }
  return null;
}
