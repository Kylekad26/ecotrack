/// Where to read why each quiz topic matters. The wording of the questions and
/// the points for each answer are this app's own; none of these organisations
/// wrote or endorses them.
library;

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
