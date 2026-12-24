import '../../core/database/app_database.dart';
import 'statistics.dart';

const knownWorkPrefix = 'known:';

const manualWorkPrefix = 'manual:';

String normaliseTitle(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[’ʼ‘`´′]'), "'")
    .replaceAll(RegExp('[‐‑‒–—―]'), '-')
    .replaceAll('ё', 'е')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class KnownSeries {
  const KnownSeries({
    required this.key,
    required this.displayName,
    required this.names,
    required this.bookNames,
    required this.titles,
    this.exactTitles = const {},
    this.icon = '📚',
  });

  final String key;
  final String displayName;
  final String icon;

  final List<String> names;

  final Map<int, String> bookNames;

  final Map<int, List<String>> titles;

  final Map<int, List<String>> exactTitles;

  int get length => bookNames.length;

  String workKey(int index) => '$knownWorkPrefix$key#$index';

  bool matchesSeriesName(String? name) {
    final n = normaliseTitle(name ?? '');
    return n.isNotEmpty && names.any(n.contains);
  }

  int? indexOf(Book book) => indexFor(
    title: book.title,
    seriesName: book.seriesName,
    seriesIndex: book.seriesIndex,
    workKey: book.workKey,
  );

  int? indexFor({required String title, String? seriesName, double? seriesIndex, String? workKey}) {
    final key = workKey;
    if (key != null) {
      if (key.startsWith(manualWorkPrefix)) return null;
      final prefix = '$knownWorkPrefix${this.key}#';
      if (key.startsWith(prefix)) return int.tryParse(key.substring(prefix.length));
      if (key.startsWith(knownWorkPrefix)) return null; 
    }
    final normalised = normaliseTitle(title);
    for (final e in exactTitles.entries) {
      if (e.value.contains(normalised)) return e.key;
    }
    for (final e in titles.entries) {
      if (e.value.any(normalised.contains)) return e.key;
    }
    if (matchesSeriesName(seriesName) && seriesIndex != null) {
      final idx = seriesIndex.round();
      if (idx >= 1 && idx <= length) return idx;
    }
    return null;
  }

  Set<int> finishedIndexes(ReadingStats s) => s.finishedEditions.map(indexOf).nonNulls.toSet();
}

const wizardSeries = KnownSeries(
  key: 'wizard',
  displayName: 'Harry Potter',
  icon: '⚡',
  names: ['harry potter', 'гарри поттер', 'гаррі поттер'],
  bookNames: {
    1: "Philosopher's Stone",
    2: 'Chamber of Secrets',
    3: 'Prisoner of Azkaban',
    4: 'Goblet of Fire',
    5: 'Order of the Phoenix',
    6: 'Half-Blood Prince',
    7: 'Deathly Hallows',
  },
  titles: {
    1: ["philosopher's stone", "sorcerer's stone", 'философский камень', 'філософський камінь'],
    2: ['chamber of secrets', 'тайная комната', 'таємна кімната'],
    3: ['prisoner of azkaban', 'узник азкабана', "в'язень азкабану", 'вязень азкабану'],
    4: ['goblet of fire', 'кубок огня', 'келих вогню'],
    5: ['order of the phoenix', 'орден феникса', 'орден фенікса'],
    6: ['half-blood prince', 'half blood prince', 'полукровка', 'напівкровний принц', 'напівкровка'],
    7: ['deathly hallows', 'дары смерти', 'смертельні реліквії'],
  },
);

const duneSeries = KnownSeries(
  key: 'dune',
  displayName: 'Dune',
  icon: '🏜️',
  names: ['dune', 'дюна'],
  bookNames: {
    1: 'Dune',
    2: 'Dune Messiah',
    3: 'Children of Dune',
    4: 'God Emperor of Dune',
    5: 'Heretics of Dune',
    6: 'Chapterhouse: Dune',
  },
  titles: {
    2: ['dune messiah', 'мессия дюны', 'месія дюни'],
    3: ['children of dune', 'дети дюны', 'діти дюни'],
    4: ['god emperor of dune', 'бог-император', 'бог-імператор'],
    5: ['heretics of dune', 'еретики дюны', 'єретики дюни'],
    6: ['chapterhouse', 'капитул дюны', 'дом глав', 'капітул дюни'],
  },
  exactTitles: {
    1: ['dune', 'дюна', 'frank herbert - dune', 'фрэнк герберт - дюна'],
  },
);

const knownSeries = [wizardSeries, duneSeries];

String? recogniseKnownWork(Book book) => recogniseKnownWorkFrom(
  title: book.title,
  seriesName: book.seriesName,
  seriesIndex: book.seriesIndex,
  workKey: book.workKey,
);

String? recogniseKnownWorkFrom({required String title, String? seriesName, double? seriesIndex, String? workKey}) {
  for (final s in knownSeries) {
    final i = s.indexFor(title: title, seriesName: seriesName, seriesIndex: seriesIndex, workKey: workKey);
    if (i != null) return s.workKey(i);
  }
  return null;
}

(KnownSeries, int)? describeKnownWork(String? workKey) {
  if (workKey == null || !workKey.startsWith(knownWorkPrefix)) return null;
  final body = workKey.substring(knownWorkPrefix.length);
  final hash = body.indexOf('#');
  if (hash < 0) return null;
  final series = knownSeries.where((s) => s.key == body.substring(0, hash)).firstOrNull;
  final index = int.tryParse(body.substring(hash + 1));
  if (series == null || index == null || !series.bookNames.containsKey(index)) return null;
  return (series, index);
}
