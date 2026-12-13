import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../common/activity.dart';
import '../common/ai.dart';
import '../common/cozy.dart';
import '../common/location.dart';
import '../common/score.dart';
import '../common/theme.dart';
import '../menu/action_plan_page.dart';
import '../quiz/questions.dart';

// ─── Dashboard ────────────────────────────────────────────────────────────────
/// A question another screen wants the chat to ask. The dashboard switches to
/// the chat, which sends it.
final ValueNotifier<String?> chatQuestion = ValueNotifier(null);

// ─── Chatbot Page ─────────────────────────────────────────────────────────────
// class ChatbotPage extends StatefulWidget {
//   final List<int> answers;
//   const ChatbotPage({super.key, required this.answers});

//   @override
//   State<ChatbotPage> createState() => _ChatbotPageState();
// }

class ChatbotPage extends StatefulWidget {
  final List<int> answers;
  const ChatbotPage({super.key, required this.answers});

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<Map<String, dynamic>> _msgs = [];

  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _addBotMessage(_buildGreeting());
      chatQuestion.addListener(_takeQuestion);
      _takeQuestion();
    });
  }

  @override
  void dispose() {
    chatQuestion.removeListener(_takeQuestion);
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Sends a question handed over by another screen.
  Future<void> _takeQuestion() async {
    final question = chatQuestion.value;
    if (question == null) return;
    chatQuestion.value = null;
    await loadPlace();
    if (!mounted) return;
    _ctrl.text = question;
    await _send();
  }

  String _buildGreeting() {
    final sb = StringBuffer();
    sb.write('Hi! I\'m your Eco Assistant 🌱\n\n');

    sb.write(
      place.value == null
          ? 'Which country and city do you live in?'
          : 'Ask me how to cut it in ${place.value}.',
    );
    return sb.toString();
  }

  void _addBotMessage(String text) {
    setState(() => _msgs.add({'text': text, 'user': false}));
    _scrollToBottom();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _isTyping) return;
    if (!aiAvailable) {
      _addBotMessage(
        'The AI assistant is not set up. Run the app with '
        '--dart-define-from-file=env.json.',
      );
      return;
    }

    _ctrl.clear();

    setState(() {
      _msgs.add({'text': text, 'user': true});
      _isTyping = true;
    });

    _scrollToBottom();

    try {
      final today = DateTime.now();
      final recent = <String>{
        for (var i = 0; i < 7; i++)
          ...?activity.value[dayKey(
            DateTime(today.year, today.month, today.day - i),
          )],
      };
      final instructions = chatInstructions(
        location: place.value?.toString(),
        score: widget.answers.isEmpty ? null : liveScore(widget.answers),
        quizSummary: buildQuizSummary(widget.answers),
        biggestWins: [
          for (final step in buildActionPlan(quizQuestions, widget.answers))
            '${step.question} now "${step.current}", could be "${step.target}"',
        ],
        about: aboutLines(),
        recentActions: [
          for (final id in recent)
            if (actionById(id) case final action?) action.label,
        ],
      );

      // The first message is the app's own greeting; Gemini starts at the user.
      final contents = <Map<String, dynamic>>[
        for (final msg in _msgs.skip(1))
          {
            'role': msg['user'] ? 'user' : 'model',
            'parts': [
              {'text': msg['text']},
            ],
          },
      ];

      final reply = await askGemini({
        'systemInstruction': {
          'parts': [
            {'text': instructions},
          ],
        },
        'contents': contents,
      }, search: true);
      if (!mounted) return;

      setState(() {
        _msgs.add({
          'text': reply?.text ?? 'AI servers are busy right now. Try later.',
          'user': false,
          'links': reply?.links,
          'searches': reply?.searches,
        });
        _isTyping = false;
      });
    } catch (e) {
      setState(() {
        _msgs.add({
          'text': 'Connection error. Please try again.',
          'user': false,
        });
        _isTyping = false;
      });
    }

    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _buildMessageText(String text, bool isUser) {
    if (isUser) {
      return Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
      );
    }

    final lines = text.split('\n');
    final spans = <InlineSpan>[];

    for (int i = 0; i < lines.length; i++) {
      if (i > 0) spans.add(const TextSpan(text: '\n'));

      final line = lines[i];

      // Bullet point formatting
      if (line.trim().startsWith('•')) {
        spans.add(
          TextSpan(
            text: '$line\n',
            style: const TextStyle(fontSize: 14, height: 1.6),
          ),
        );
        continue;
      }

      // Bold formatting using **text**
      final parts = line.split('**');

      for (int j = 0; j < parts.length; j++) {
        if (j % 2 == 1) {
          spans.add(
            TextSpan(
              text: parts[j],
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          );
        } else {
          spans.add(
            TextSpan(
              text: parts[j],
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          );
        }
      }
    }

    return RichText(
      text: TextSpan(
        children: spans,
        style: DefaultTextStyle.of(context).style,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            itemCount: _msgs.length,
            itemBuilder: (_, i) {
              final isUser = _msgs[i]['user'] as bool;

              return Align(
                alignment: isUser
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.82,
                  ),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isUser ? accent : Cozy.surface(context),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(22),
                      topRight: const Radius.circular(22),
                      bottomLeft: Radius.circular(isUser ? 22 : 6),
                      bottomRight: Radius.circular(isUser ? 6 : 22),
                    ),
                    border: Border.all(
                      color: isUser
                          ? Cozy.darken(accent, 0.15)
                          : Cozy.outline(context),
                      width: 2,
                    ),
                    boxShadow: Cozy.lip(
                      isUser ? Cozy.darken(accent) : Cozy.outline(context),
                      3,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildMessageText(_msgs[i]['text'], isUser),
                      _SearchLinks(
                        links: _msgs[i]['links'] as List<WebLink>?,
                        searches: _msgs[i]['searches'] as List<String>?,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        if (!_isTyping)
          ActionChip(
            avatar: const Icon(Icons.travel_explore_rounded, size: 18),
            label: const Text('Find local projects'),
            shape: const StadiumBorder(),
            onPressed: () async {
              if (place.value == null) await askPlace(context);
              if (place.value == null || !mounted) return;
              _ctrl.text = 'Find local environmental projects I can join';
              await _send();
            },
          ),

        // Typing indicator
        if (_isTyping)
          Padding(
            padding: const EdgeInsets.only(left: 24, bottom: 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: Cozy.box(context, radius: 22),
                  child: Row(
                    children: [
                      _DotPulse(accent: colorNotifier.value, delay: 0),
                      const SizedBox(width: 4),
                      _DotPulse(accent: colorNotifier.value, delay: 200),
                      const SizedBox(width: 4),
                      _DotPulse(accent: colorNotifier.value, delay: 400),
                    ],
                  ),
                ),
              ],
            ),
          ),

        // Input bar
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            border: Border(top: BorderSide(color: Cozy.muted)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  onSubmitted: (_) => _send(),
                  maxLines: null,
                  decoration: InputDecoration(
                    hintText: 'Ask about sustainability...',
                    hintStyle: TextStyle(color: Cozy.muted, fontSize: 14),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: accent,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: _send,
                  borderRadius: BorderRadius.circular(14),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> openLink(BuildContext context, Uri url) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open the link.')),
    );
  }
}

/// The pages behind a searched answer. Google asks apps that use its search to
/// offer the searches too.
class _SearchLinks extends StatelessWidget {
  final List<WebLink>? links;
  final List<String>? searches;
  const _SearchLinks({this.links, this.searches});

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final link in links ?? const <WebLink>[])
        (Icons.open_in_new_rounded, link.title, Uri.parse(link.url)),
      for (final query in (searches ?? const <String>[]).take(2))
        (
          Icons.search_rounded,
          query,
          Uri.https('www.google.com', '/search', {'q': query}),
        ),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (icon, label, url) in chips)
            ActionChip(
              avatar: Icon(icon, size: 16),
              label: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              shape: const StadiumBorder(),
              onPressed: () => openLink(context, url),
            ),
        ],
      ),
    );
  }
}

class _DotPulse extends StatefulWidget {
  final Color accent;
  final int delay;
  const _DotPulse({required this.accent, required this.delay});

  @override
  State<_DotPulse> createState() => _DotPulseState();
}

class _DotPulseState extends State<_DotPulse>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _anim = Tween<double>(
      begin: 0.4,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: widget.accent, shape: BoxShape.circle),
      ),
    );
  }
}
