import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../common/cozy.dart';
import '../common/navigation.dart';
import '../common/score.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const _features = [
    (Icons.lightbulb_rounded, 'Tips', 'Guides picked for where you live.'),
    (Icons.check_circle_rounded, 'Track', 'Tap what you did, or describe it.'),
    (Icons.bar_chart_rounded, 'Progress', 'Your week and biggest sources.'),
    (Icons.forum_rounded, 'Chat', 'Ask questions and find local projects.'),
    (Icons.menu_rounded, 'Menu', 'Badges, leaderboard and settings.'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: menuLeading(context),
      title: const Text('About EcoTrack'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Center(
          child: ClipOval(
            child: Image(
              image: AssetImage('assets/images/app_icon.png'),
              width: 96,
              height: 96,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'EcoTrack',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Estimate your carbon footprint, build better habits and find '
          'ways to act where you live.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Cozy.muted),
        ),
        const SizedBox(height: 20),
        for (final (i, (icon, title, text)) in _features.indexed)
          Card(
            child: ListTile(
              leading: CozyBubble(icon, i),
              title: Text(title),
              subtitle: Text(text),
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          'Your score is an estimate made for learning, not a scientific '
          'measurement. AI answers can be wrong; check important facts.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Cozy.muted, fontSize: 12),
        ),
      ],
    ),
  );
}

// ─── Resources Page ───────────────────────────────────────────────────────────
void showSource(BuildContext context, Reading source) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(source.title),
      content: SelectableText(source.url),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: source.url));
            Navigator.pop(context);
          },
          child: const Text('Copy link'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// A small "read more" line under a quiz question.
class SourceNote extends StatelessWidget {
  final Reading source;
  const SourceNote(this.source, {super.key});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => showSource(context, source),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.menu_book_rounded, size: 16, color: Cozy.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Read why: ${source.title}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Cozy.muted),
            ),
          ),
        ],
      ),
    ),
  );
}

class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('Sources & scoring'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CozyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('How your score works', style: heading),
                const SizedBox(height: 8),
                const Text(
                  'Lower is better. Your quiz sets the starting score from 0 '
                  'to 100. Actions from the last 7 days then move it: at most '
                  '$dayLimit points in a day and $weekLimit in the week. Each '
                  'action counts once a day. These weights are estimates made '
                  'for this app, not a scientific measurement.',
                ),
                const SizedBox(height: 12),
                for (final a in ecoActions)
                  Text('${a.change > 0 ? '+' : ''}${a.change}   ${a.label}'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Further reading', style: heading),
          const SizedBox(height: 4),
          const Text(
            'The quiz questions were written for this app. These pages explain '
            'why each topic matters.',
            style: TextStyle(color: Cozy.muted),
          ),
          const SizedBox(height: 8),
          for (final source in {...questionSources})
            Card(
              child: ListTile(
                title: Text(source.title, style: const TextStyle(fontSize: 14)),
                onTap: () => showSource(context, source),
              ),
            ),
        ],
      ),
    );
  }
}

class Reading {
  final String title;
  final String url;
  const Reading(this.title, this.url);
}

const _who = Reading(
  'WHO: Cycling and walking help save lives and mitigate climate change',
  'https://www.who.int/europe/news-room/07-06-2022-cycling-and-walking-can-help-reduce-physical-inactivity-and-air-pollution--save-lives-and-mitigate-climate-change',
);
const _unep = Reading(
  'UNEP: 10 ways you can help fight the climate crisis',
  'https://www.unep.org/news-and-stories/story/10-ways-you-can-help-fight-climate-crisis',
);
const _actNow = Reading(
  'United Nations: ActNow',
  'https://www.un.org/en/actnow',
);
const _iea = Reading(
  'IEA: The Future of Cooling',
  'https://www.iea.org/reports/the-future-of-cooling',
);
const _foodWaste = Reading(
  'UNEP: Food Waste Index Report 2024',
  'https://www.unep.org/resources/publication/food-waste-index-report-2024',
);
const _plastic = Reading(
  'UNEP: How to reduce the impacts of single-use plastic products',
  'https://www.unep.org/news-and-stories/story/how-reduce-impacts-single-use-plastic-products',
);
const _shower = Reading(
  'US EPA WaterSense: Showerheads',
  'https://www.epa.gov/watersense/showerheads',
);
const _eWaste = Reading(
  'WHO: Electronic waste fact sheet',
  'https://www.who.int/news-room/fact-sheets/detail/electronic-waste-(e-waste)',
);
const _textiles = Reading(
  'UNEP: The environmental costs of fast fashion',
  'https://www.unep.org/news-and-stories/story/environmental-costs-fast-fashion',
);

/// One per quiz question, in order.
const questionSources = [
  _who, // how you travel
  _actNow, // how far you travel
  _iea, // air conditioning and heating
  _actNow, // household electricity
  _unep, // diet
  _plastic, // delivery and takeaway
  _foodWaste, // daily waste
  _unep, // recycling
  _shower, // showers
  _actNow, // switching things off
  _eWaste, // electronic devices
  _textiles, // buying clothes and products
  _plastic, // reusable bags and bottles
  _plastic, // packaged food
  _actNow, // everyday eco habits
];
