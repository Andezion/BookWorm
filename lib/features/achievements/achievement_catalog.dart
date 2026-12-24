import '../../core/database/app_database.dart';
import '../../domain/services/known_works.dart';
import '../../domain/services/statistics.dart';
import '../../themes/engine/theme_package.dart';

export '../../domain/services/known_works.dart' show KnownSeries, duneSeries, knownSeries, wizardSeries;

enum AchievementCategory {
  general('General'),
  streak('Streaks'),
  series('Series'),
  author('Authors'),
  genre('Genres'),
  hidden('Secret');

  const AchievementCategory(this.label);

  final String label;
}

enum RewardType { appTheme, typography, frame, readerFont }

class Reward {
  const Reward(this.type, this.id);

  final RewardType type;
  final String id;
}

class AchievementProgress {
  const AchievementProgress(this.current, this.target);

  final num current;
  final num target;

  bool get done => current >= target;
  double get fraction => target == 0 ? 1 : (current / target).clamp(0, 1).toDouble();
}

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.category,
    required this.evaluate,
    this.rarity = Rarity.common,
    this.rewards = const [],
    this.hidden = false,
    this.seriesKey,
  });

  final String id;
  final String title;
  final String description;
  final String icon;
  final AchievementCategory category;
  final Rarity rarity;
  final List<Reward> rewards;

  final bool hidden;

  final String? seriesKey;
  final AchievementProgress Function(ReadingStats stats) evaluate;
}

bool _genreMatches(Book b, RegExp re) => splitGenres(b.genres).any((g) => re.hasMatch(g.toLowerCase()));

final _sf = RegExp(r'science fiction|sci-?fi|^sf|space|cyberpunk|научн|фантастик');
final _fantasy = RegExp(r'fantasy|фэнтези|фентези');

AchievementProgress _count(num value, num target) => AchievementProgress(value, target);

const _ordinals = {2: 'second', 3: 'third', 4: 'fourth', 5: 'fifth', 6: 'sixth', 7: 'seventh'};

Achievement _wizardBook(
  int book,
  String title,
  String icon,
  String themeId,
  String frameId, {
  Rarity rarity = Rarity.epic,
  Reward? extra,
}) => Achievement(
  id: 'wizard_$book',
  title: title,
  description: 'Finish the ${_ordinals[book]} Harry Potter book.',
  icon: icon,
  category: AchievementCategory.series,
  rarity: rarity,
  seriesKey: 'wizard',
  rewards: [Reward(RewardType.appTheme, themeId), Reward(RewardType.frame, frameId), ?extra],
  evaluate: (s) => _count(wizardSeries.finishedIndexes(s).contains(book) ? 1 : 0, 1),
);

final List<Achievement> achievementCatalog = [
  Achievement(
    id: 'first_book',
    title: 'First Chapter',
    description: 'Finish your first book.',
    icon: '📖',
    category: AchievementCategory.general,
    rarity: Rarity.rare,
    rewards: const [
      Reward(RewardType.appTheme, 'first_chapter'),
      Reward(RewardType.frame, 'leaf'),
      Reward(RewardType.readerFont, 'EB Garamond'),
    ],
    evaluate: (s) => _count(s.finishedBooks.length, 1),
  ),
  Achievement(
    id: 'books_10',
    title: 'Bookworm',
    description: 'Finish 10 books.',
    icon: '🐛',
    category: AchievementCategory.general,
    rarity: Rarity.rare,
    rewards: const [
      Reward(RewardType.appTheme, 'bookworm'),
      Reward(RewardType.typography, 'scholar'),
      Reward(RewardType.readerFont, 'Cormorant Garamond'),
    ],
    evaluate: (s) => _count(s.finishedBooks.length, 10),
  ),
  Achievement(
    id: 'books_25',
    title: 'Bibliophile',
    description: 'Finish 25 books.',
    icon: '📚',
    category: AchievementCategory.general,
    rarity: Rarity.epic,
    rewards: const [Reward(RewardType.typography, 'royal')],
    evaluate: (s) => _count(s.finishedBooks.length, 25),
  ),
  Achievement(
    id: 'books_50',
    title: 'Legendary Reader',
    description: 'Finish 50 books.',
    icon: '👑',
    category: AchievementCategory.general,
    rarity: Rarity.legendary,
    rewards: const [Reward(RewardType.appTheme, 'legendary_reader'), Reward(RewardType.frame, 'crown')],
    evaluate: (s) => _count(s.finishedBooks.length, 50),
  ),
  Achievement(
    id: 'books_100',
    title: 'Archmage of Pages',
    description: 'Finish 100 books.',
    icon: '🧙',
    category: AchievementCategory.general,
    rarity: Rarity.legendary,
    evaluate: (s) => _count(s.finishedBooks.length, 100),
  ),
  Achievement(
    id: 'pages_1000',
    title: 'A Thousand Pages',
    description: 'Read 1 000 pages.',
    icon: '📄',
    category: AchievementCategory.general,
    evaluate: (s) => _count(s.totalPages, 1000),
  ),
  Achievement(
    id: 'pages_10000',
    title: 'Ten Thousand Pages',
    description: 'Read 10 000 pages.',
    icon: '🗻',
    category: AchievementCategory.general,
    rarity: Rarity.epic,
    evaluate: (s) => _count(s.totalPages, 10000),
  ),

  Achievement(
    id: 'streak_7',
    title: 'Eternal Flame',
    description: 'Read 7 days in a row.',
    icon: '🔥',
    category: AchievementCategory.streak,
    rarity: Rarity.rare,
    rewards: const [Reward(RewardType.appTheme, 'ember'), Reward(RewardType.frame, 'flame')],
    evaluate: (s) => _count(s.longestStreak, 7),
  ),
  Achievement(
    id: 'streak_30',
    title: 'Unstoppable',
    description: 'Read 30 days in a row.',
    icon: '☄️',
    category: AchievementCategory.streak,
    rarity: Rarity.epic,
    evaluate: (s) => _count(s.longestStreak, 30),
  ),

  Achievement(
    id: 'wizard_1',
    title: 'The Boy Who Lived',
    description: 'Finish the first Harry Potter book.',
    icon: '⚡',
    category: AchievementCategory.series,
    rarity: Rarity.epic,
    seriesKey: 'wizard',
    rewards: const [
      Reward(RewardType.appTheme, 'wizard_beginning'),
      Reward(RewardType.frame, 'scarlet'),
      Reward(RewardType.typography, 'arcane'),
      Reward(RewardType.readerFont, 'Cinzel'),
    ],
    evaluate: (s) => _count(wizardSeries.finishedIndexes(s).contains(1) ? 1 : 0, 1),
  ),
  _wizardBook(2, 'The Chamber Is Open', '🐍', 'wizard_chamber', 'serpent', extra: const Reward(RewardType.readerFont, 'Spectral')),
  _wizardBook(3, 'Expecto Patronum', '🌕', 'wizard_azkaban', 'moonlit', extra: const Reward(RewardType.readerFont, 'IM Fell English')),
  _wizardBook(4, 'Champion of Three Schools', '🏆', 'wizard_goblet', 'blue_flame'),
  _wizardBook(5, 'Rise of the Phoenix', '🪶', 'wizard_phoenix', 'phoenix'),
  _wizardBook(6, 'Potions Prodigy', '⚗️', 'wizard_prince', 'cauldron', extra: const Reward(RewardType.typography, 'princes_hand')),
  _wizardBook(7, 'Always', '🦌', 'wizard_hallows', 'relics', rarity: Rarity.legendary),
  Achievement(
    id: 'wizard_all',
    title: 'Mischief Managed',
    description: 'Finish all seven Harry Potter books.',
    icon: '🏰',
    category: AchievementCategory.series,
    rarity: Rarity.legendary,
    seriesKey: 'wizard',
    rewards: const [Reward(RewardType.appTheme, 'wizard_legendary'), Reward(RewardType.frame, 'houses')],
    evaluate: (s) => _count(wizardSeries.finishedIndexes(s).length, 7),
  ),
  Achievement(
    id: 'dune_1',
    title: 'Fear Is the Mind-Killer',
    description: 'Finish the first Dune book.',
    icon: '🏜️',
    category: AchievementCategory.series,
    rarity: Rarity.epic,
    seriesKey: 'dune',
    rewards: const [
      Reward(RewardType.appTheme, 'desert_planet'),
      Reward(RewardType.frame, 'sand'),
      Reward(RewardType.typography, 'sandscript'),
    ],
    evaluate: (s) => _count(duneSeries.finishedIndexes(s).contains(1) ? 1 : 0, 1),
  ),
  Achievement(
    id: 'dune_all',
    title: 'Kwisatz Haderach',
    description: 'Finish all six Dune books by Frank Herbert.',
    icon: '🪱',
    category: AchievementCategory.series,
    rarity: Rarity.legendary,
    seriesKey: 'dune',
    rewards: const [Reward(RewardType.appTheme, 'spice_emperor')],
    evaluate: (s) => _count(duneSeries.finishedIndexes(s).length, 6),
  ),
  Achievement(
    id: 'series_any',
    title: 'Completionist',
    description: 'Finish every book of any series in your library (2+ books).',
    icon: '🧩',
    category: AchievementCategory.series,
    rarity: Rarity.rare,
    evaluate: (s) => _count(s.series.any((x) => x.books.length >= 2 && x.fraction == 1) ? 1 : 0, 1),
  ),

  Achievement(
    id: 'reread_1',
    title: 'Old Friend',
    description: 'Read the same book a second time.',
    icon: '🔁',
    category: AchievementCategory.general,
    rarity: Rarity.rare,
    evaluate: (s) => _count(s.timesReadByWork.values.fold(0, (a, b) => b > a ? b : a), 2),
  ),
  Achievement(
    id: 'reread_5',
    title: 'Comfort Read',
    description: 'Read the same book five times.',
    icon: '🫖',
    category: AchievementCategory.general,
    rarity: Rarity.epic,
    evaluate: (s) => _count(s.timesReadByWork.values.fold(0, (a, b) => b > a ? b : a), 5),
  ),
  Achievement(
    id: 'polyglot',
    title: 'Polyglot',
    description: 'Finish the same book in two different languages.',
    icon: '🌍',
    category: AchievementCategory.general,
    rarity: Rarity.epic,
    evaluate: (s) => _count(s.worksReadInLanguages(2), 1),
  ),

  Achievement(
    id: 'author_fan',
    title: 'Devoted Fan',
    description: 'Finish 3 books by the same author.',
    icon: '✍️',
    category: AchievementCategory.author,
    rewards: const [Reward(RewardType.readerFont, 'Alegreya')],
    evaluate: (s) => _count(s.authorCounts.values.firstOrNull ?? 0, 3),
  ),
  Achievement(
    id: 'tolkien',
    title: 'There and Back Again',
    description: 'Finish a book by J. R. R. Tolkien.',
    icon: '💍',
    category: AchievementCategory.author,
    rarity: Rarity.epic,
    rewards: const [Reward(RewardType.appTheme, 'enchanted_forest')],
    evaluate: (s) => _count(
      s.finishedBooks.any((b) => RegExp('tolkien|толкин').hasMatch(b.author.toLowerCase())) ? 1 : 0,
      1,
    ),
  ),
  Achievement(
    id: 'authors_10',
    title: 'Many Voices',
    description: 'Finish books by 10 different authors.',
    icon: '🎭',
    category: AchievementCategory.author,
    rarity: Rarity.rare,
    evaluate: (s) => _count(s.authorCounts.length, 10),
  ),

  Achievement(
    id: 'sf_explorer',
    title: 'Science Fiction Explorer',
    description: 'Finish 10 science fiction books.',
    icon: '🚀',
    category: AchievementCategory.genre,
    rarity: Rarity.epic,
    rewards: const [
      Reward(RewardType.appTheme, 'galactic'),
      Reward(RewardType.frame, 'nebula'),
      Reward(RewardType.typography, 'starship'),
      Reward(RewardType.readerFont, 'Exo 2'),
    ],
    evaluate: (s) => _count(s.finishedBooks.where((b) => _genreMatches(b, _sf)).length, 10),
  ),
  Achievement(
    id: 'fantasy_5',
    title: 'Dragon Rider',
    description: 'Finish 5 fantasy books.',
    icon: '🐉',
    category: AchievementCategory.genre,
    rarity: Rarity.rare,
    rewards: const [Reward(RewardType.typography, 'elvish')],
    evaluate: (s) => _count(s.finishedBooks.where((b) => _genreMatches(b, _fantasy)).length, 5),
  ),
  Achievement(
    id: 'genres_5',
    title: 'Omnivore',
    description: 'Finish books in 5 different genres.',
    icon: '🍱',
    category: AchievementCategory.genre,
    evaluate: (s) => _count(s.genreCounts.length, 5),
  ),

  Achievement(
    id: 'night_owl',
    title: 'Night Owl',
    description: 'Read for 15+ minutes between midnight and 4 AM.',
    icon: '🦉',
    category: AchievementCategory.hidden,
    hidden: true,
    evaluate: (s) => _count(
      s.sessions.any((x) => x.startedAt.hour < 4 && x.durationSeconds >= 900) ? 1 : 0,
      1,
    ),
  ),
  Achievement(
    id: 'marathon',
    title: 'Marathon',
    description: 'Read for 2 hours in a single session.',
    icon: '🏃',
    category: AchievementCategory.hidden,
    hidden: true,
    rarity: Rarity.rare,
    evaluate: (s) => _count(s.sessions.any((x) => x.durationSeconds >= 7200) ? 1 : 0, 1),
  ),
  Achievement(
    id: 'one_sitting',
    title: 'In One Sitting',
    description: 'Finish a whole book on the day you started it.',
    icon: '⚡',
    category: AchievementCategory.hidden,
    hidden: true,
    rarity: Rarity.rare,
    evaluate: (s) {
      final firstSession = <int, DateTime>{};
      for (final x in s.sessions) {
        firstSession.putIfAbsent(x.bookId, () => x.startedAt);
      }
      final hit = s.finishedBooks.any((b) {
        final start = firstSession[b.id];
        return start != null && b.finishedAt != null && dayOf(start) == dayOf(b.finishedAt!) && b.pageCount >= 50;
      });
      return _count(hit ? 1 : 0, 1);
    },
  ),
];

Achievement? achievementById(String id) => achievementCatalog.where((a) => a.id == id).firstOrNull;

List<Achievement> newlyEarned(ReadingStats stats, Set<String> alreadyUnlocked) => [
  for (final a in achievementCatalog)
    if (!alreadyUnlocked.contains(a.id) && a.evaluate(stats).done) a,
];

Map<RewardType, Set<String>> rewardsFor(Set<String> unlocked) {
  final map = {for (final t in RewardType.values) t: <String>{}};
  for (final a in achievementCatalog) {
    if (!unlocked.contains(a.id)) continue;
    for (final r in a.rewards) {
      map[r.type]!.add(r.id);
    }
  }
  return map;
}

Achievement? unlockerOf(RewardType type, String id) =>
    achievementCatalog.where((a) => a.rewards.any((r) => r.type == type && r.id == id)).firstOrNull;
