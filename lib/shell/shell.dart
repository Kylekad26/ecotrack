/// The four tabs and the sidebar. Each has its own navigator, so the tab bar stays on screen
/// and keeps its place wherever the user goes.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../chat/chat_page.dart';
import '../common/activity.dart';
import '../common/cozy.dart';
import '../common/location.dart';
import '../common/navigation.dart';
import '../common/score.dart';
import '../common/theme.dart';
import '../menu/action_plan_page.dart';
import '../menu/avatar_page.dart';
import '../menu/info_pages.dart';
import '../menu/leaderboard_page.dart';
import '../menu/profile_page.dart';
import '../menu/settings_page.dart';
import '../progress/dashboard_page.dart';
import '../quiz/questions.dart';
import '../quiz/quiz_screen.dart';
import '../tips/tips_page.dart';
import '../track/track_page.dart';

const _tabs = [
  CozyTab('Tips', Icons.lightbulb_rounded),
  CozyTab('Track', Icons.check_circle_rounded),
  CozyTab('Progress', Icons.bar_chart_rounded),
  CozyTab('Chat', Icons.forum_rounded),
];

class DashboardScreen extends StatefulWidget {
  final List<int> answers;
  const DashboardScreen({super.key, required this.answers});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _tab = 0;
  final _scaffold = GlobalKey<ScaffoldState>();
  final _visited = {0};
  final _navigators = List.generate(
    _tabs.length,
    (_) => GlobalKey<NavigatorState>(),
  );

  @override
  void initState() {
    super.initState();
    chatQuestion.addListener(_openChat);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await loadActivity();
      await loadPlace();
      await loadAboutYou();
      try {
        // Replaces any older, email-based name on the leaderboard.
        await syncLeaderboard(widget.answers);
      } catch (e) {
        debugPrint('Could not update the leaderboard: $e');
      }
      if (!(place.value?.complete ?? false) && mounted) {
        await askPlace(context);
      }
    });
  }

  @override
  void dispose() {
    chatQuestion.removeListener(_openChat);
    super.dispose();
  }

  void _openChat() {
    if (chatQuestion.value != null && mounted) _select(3);
  }

  /// Choosing the current tab again goes back to its first page.
  void _select(int i) {
    if (i == _tab) {
      _navigators[i].currentState?.popUntil((r) => r.isFirst);
      return;
    }
    // A tab always comes back on its own first page.
    _navigators[_tab].currentState?.popUntil((r) => r.isFirst);
    setState(() {
      _tab = i;
      _visited.add(i);
    });
  }

  /// Sidebar pages replace each other rather than piling up.
  void _openPage(Widget page) {
    final navigator = _navigators[_tab].currentState;
    navigator?.popUntil((r) => r.isFirst);
    navigator?.push(
      MaterialPageRoute(
        builder: (_) => MenuScope(
          open: () => _scaffold.currentState?.openDrawer(),
          child: page,
        ),
      ),
    );
  }

  void _back() {
    final navigator = _navigators[_tab].currentState;
    if (_scaffold.currentState?.isDrawerOpen ?? false) {
      _scaffold.currentState?.closeDrawer();
    } else if (navigator != null && navigator.canPop()) {
      navigator.pop();
    } else if (_tab != 0) {
      _select(0);
    } else {
      SystemNavigator.pop();
    }
  }

  Widget _root(int i) => switch (i) {
    0 => Scaffold(
      appBar: AppBar(
        leading: const MenuButton(),
        title: const Text('EcoTrack'),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([activity, place]),
        builder: (_, _) => SuggestionsPage(answers: widget.answers),
      ),
    ),
    1 => TrackPage(answers: widget.answers),
    2 => ListenableBuilder(
      listenable: activity,
      builder: (_, _) => _progress(),
    ),
    _ => Scaffold(
      appBar: AppBar(
        leading: const MenuButton(),
        title: const Text('Eco Assistant'),
      ),
      body: ChatbotPage(answers: widget.answers),
    ),
  };

  Widget _progress() {
    final today = DateTime.now();
    final quiz = computePercentage(widget.answers);
    final days = activity.value.keys.toList()..sort();
    final recent = <String, int>{
      for (var i = 0; i < 7; i++)
        if (days.isNotEmpty &&
            dayKey(
                  DateTime(today.year, today.month, today.day - i),
                ).compareTo(days.first) >=
                0)
          dayKey(DateTime(today.year, today.month, today.day - i)): scoreOn(
            quiz,
            activity.value,
            DateTime(today.year, today.month, today.day - i),
          ),
    };
    return CarbonDashboardPage(
      weeklyScores: weekScores(
        recent,
        liveScore(widget.answers).toDouble(),
        today,
      ),
      days: weekLabels(today),
      answers: widget.answers,
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: ValueListenableBuilder<Color>(
      valueListenable: colorNotifier,
      builder: (context, accent, _) => Scaffold(
        key: _scaffold,
        drawer: _SideMenu(answers: widget.answers, open: _openPage),
        body: IndexedStack(
          index: _tab,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              if (_visited.contains(i))
                Navigator(
                  key: _navigators[i],
                  onGenerateRoute: (_) => MaterialPageRoute(
                    builder: (_) => MenuScope(
                      open: () => _scaffold.currentState?.openDrawer(),
                      child: _root(i),
                    ),
                  ),
                )
              else
                const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: CozyTabBar(
          tabs: _tabs,
          selected: _tab,
          color: accent,
          onSelect: _select,
        ),
      ),
    ),
  );
}

/// Everything about the user and the app.
class _SideMenu extends StatelessWidget {
  final List<int> answers;

  /// Shows a page inside the current tab, so the tab bar stays.
  final void Function(Widget page) open;
  const _SideMenu({required this.answers, required this.open});

  void _open(BuildContext context, Widget page) {
    Scaffold.of(context).closeDrawer();
    open(page);
  }

  Future<void> _retake(BuildContext context) async {
    final root = Navigator.of(context, rootNavigator: true);
    root.push(MaterialPageRoute(builder: (_) => const QuizScreen()));
  }

  @override
  Widget build(BuildContext outer) => Builder(builder: _items);

  Widget _items(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    final pages = <(IconData, String, VoidCallback)>[
      (
        Icons.person_rounded,
        'Profile and badges',
        () => _open(
          context,
          ProfilePage(
            ecoPoints: ecoPointsFor(activity.value),
            streak: currentStreak(activity.value.keys.toSet(), DateTime.now()),
            score: liveScore(answers),
          ),
        ),
      ),
      (
        Icons.park_rounded,
        'Eco avatar',
        () => _open(context, AvatarPage(score: liveScore(answers))),
      ),
      (
        Icons.leaderboard_rounded,
        'Leaderboard',
        () => _open(context, const LeaderboardPage()),
      ),
      (
        Icons.flag_rounded,
        'Action plan',
        () => _open(
          context,
          ActionPlanPage(questions: quizQuestions, answers: answers),
        ),
      ),
      (Icons.refresh_rounded, 'Retake quiz', () => _retake(context)),
    ];
    final account = <(IconData, String, VoidCallback)>[
      (
        Icons.palette_rounded,
        'Settings',
        () => _open(context, const SettingsPage()),
      ),
      (
        Icons.menu_book_rounded,
        'Sources and scoring',
        () => _open(context, const SourcesPage()),
      ),
      (
        Icons.info_rounded,
        'About EcoTrack',
        () => _open(context, const AboutPage()),
      ),
    ];

    Widget tile(int i, (IconData, String, VoidCallback) item) => ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: CozyBubble(item.$1, i, size: 36),
      title: Text(item.$2, style: const TextStyle(fontSize: 15)),
      onTap: item.$3,
    );

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 24,
                    backgroundImage: AssetImage('assets/images/profile.png'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'EcoTrack',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          email,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Cozy.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(indent: 20, endIndent: 20, thickness: 2, height: 8),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (final (i, item) in pages.indexed) tile(i, item),
                  const Divider(indent: 20, endIndent: 20, thickness: 2),
                  for (final (i, item) in account.indexed)
                    tile(pages.length + i, item),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
