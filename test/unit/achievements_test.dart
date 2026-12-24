import 'package:flutter_test/flutter_test.dart';
import 'package:readstuff/core/database/app_database.dart';
import 'package:readstuff/domain/services/statistics.dart';
import 'package:readstuff/features/achievements/achievement_catalog.dart';
import 'package:readstuff/themes/engine/theme_package.dart';
import 'package:readstuff/themes/packages/builtin_themes.dart';

var _id = 0;

Book book(
  String title, {
  String author = 'Someone',
  String? series,
  double? index,
  String genres = '',
  bool finished = true,
  int pages = 300,
  DateTime? finishedAt,
  int? timesRead,
  String? language,
  String? workKey,
}) => Book(
  id: ++_id,
  title: title,
  author: author,
  genres: genres,
  language: language,
  workKey: workKey,
  timesRead: timesRead ?? (finished ? 1 : 0),
  seriesName: series,
  seriesIndex: index,
  format: 'epub',
  fileName: '$_id.epub',
  fileHash: 'h$_id',
  fileSize: 1,
  pageCount: pages,
  progress: finished ? 1 : 0,
  status: finished ? ReadingStatus.finished : ReadingStatus.notStarted,
  favorite: false,
  addedAt: DateTime(2026, 1, 1),
  finishedAt: finished ? (finishedAt ?? DateTime(2026, 2, 1)) : null,
);

ReadingSession session(DateTime start, {int minutes = 30, int pages = 20, int bookId = 1}) => ReadingSession(
  id: ++_id,
  bookId: bookId,
  startedAt: start,
  endedAt: start.add(Duration(minutes: minutes)),
  startProgress: 0,
  endProgress: 0.1,
  pagesRead: pages,
  durationSeconds: minutes * 60,
);

Set<String> earned(List<Book> books, [List<ReadingSession> sessions = const []]) =>
    newlyEarned(ReadingStats(books, sessions, now: DateTime(2026, 3, 10, 12)), {}).map((a) => a.id).toSet();

void main() {
  test('first finished book unlocks First Chapter and its rewards', () {
    final ids = earned([book('Any book')]);
    expect(ids, contains('first_book'));
    final rewards = rewardsFor(ids);
    expect(rewards[RewardType.appTheme], contains('first_chapter'));
  });

  test('Harry Potter book 1 recognised by Russian title without series metadata', () {
    final ids = earned([book('Гарри Поттер и философский камень')]);
    expect(ids, contains('wizard_1'));
    expect(ids, isNot(contains('wizard_all')));
  });

  test('all seven Harry Potter books via series index unlock the legendary theme', () {
    final books = [for (var i = 1; i <= 7; i++) book('Book $i', series: 'Harry Potter', index: i.toDouble())];
    final ids = earned(books);
    expect(ids, containsAll(['wizard_1', 'wizard_all', 'series_any']));
    expect(rewardsFor(ids)[RewardType.appTheme], contains('wizard_legendary'));
  });

  test('every Harry Potter book unlocks its own animated theme', () {
    final titles = {
      2: 'Harry Potter and the Chamber of Secrets',
      3: 'Гарри Поттер и узник Азкабана',
      4: 'Harry Potter and the Goblet of Fire',
      5: 'Harry Potter and the Order of the Phoenix',
      6: 'Гарри Поттер и Принц-полукровка',
      7: 'Harry Potter and the Deathly Hallows',
    };
    final seenThemes = <String>{};
    for (final MapEntry(key: n, value: title) in titles.entries) {
      final ids = earned([book(title)]);
      expect(ids, contains('wizard_$n'), reason: title);
      expect(ids, isNot(contains('wizard_1')), reason: title);
      final themeId = rewardsFor({'wizard_$n'})[RewardType.appTheme]!.single;
      final theme = BuiltinThemes.byId(themeId);
      expect(theme.id, themeId, reason: 'theme for book $n exists');
      expect(theme.effect, isNot(ThemeEffect.none), reason: 'theme for book $n is animated');
      seenThemes.add(theme.id);
    }
    expect(seenThemes, hasLength(6));
  });

  test('Ukrainian titles and odd apostrophes are recognised', () {
    expect(wizardSeries.indexOf(book('Гаррі Поттер і філософський камінь')), 1);
    expect(wizardSeries.indexOf(book('Гаррі Поттер і вʼязень Азкабану')), 3);
    expect(wizardSeries.indexOf(book('Harry Potter and the Sorcerer`s Stone')), 1);
    expect(wizardSeries.indexOf(book('Harry Potter and the Half–Blood Prince')), 6);
    expect(duneSeries.indexOf(book('Діти Дюни')), 3);
  });

  test('a book linked by hand counts, whatever its title', () {
    final linked = book('HP1_scan_final_v2', workKey: 'known:wizard#1');
    expect(earned([linked]), contains('wizard_1'));
    final opted = book("Harry Potter and the Philosopher's Stone", workKey: 'manual:5');
    expect(earned([opted]), isNot(contains('wizard_1')));
  });

  test('a book that was finished and started over still counts as read', () {
    final rereading = book("Harry Potter and the Philosopher's Stone", finished: false, timesRead: 1);
    expect(earned([rereading]), containsAll(['first_book', 'wizard_1']));
  });

  test('re-reads and languages', () {
    expect(earned([book('Comfort', timesRead: 2)]), contains('reread_1'));
    expect(earned([book('Once')]), isNot(contains('reread_1')));
    final en = book('Dune', language: 'en', workKey: 'known:dune#1');
    final uk = book('Дюна', language: 'uk', workKey: 'known:dune#1');
    final stats = ReadingStats([en, uk], const []);
    expect(stats.finishedBooks, hasLength(1));
    expect(stats.timesReadByWork['known:dune#1'], 2);
    expect(earned([en, uk]), containsAll(['polyglot', 'reread_1', 'dune_1']));
  });

  test('"Dune" matches exactly but "Dune Messiah" is book 2', () {
    expect(duneSeries.indexOf(book('Dune')), 1);
    expect(duneSeries.indexOf(book('Dune Messiah')), 2);
    expect(duneSeries.indexOf(book('Dunes of Mars')), isNull);
    expect(earned([book('Dune Messiah')]), isNot(contains('dune_1')));
  });

  test('genre achievements count matching finished books only', () {
    final books = [
      for (var i = 0; i < 10; i++) book('SF $i', genres: 'Science Fiction'),
      book('Unread SF', genres: 'Science Fiction', finished: false),
    ];
    expect(earned(books), contains('sf_explorer'));
    expect(earned(books.take(9).toList()), isNot(contains('sf_explorer')));
  });

  test('streaks: current and longest', () {
    final sessions = [
      for (var d = 1; d <= 7; d++) session(DateTime(2026, 3, d, 20)), 
      session(DateTime(2026, 3, 9, 21)), 
      session(DateTime(2026, 3, 10, 8)),
    ];
    final stats = ReadingStats(const [], sessions, now: DateTime(2026, 3, 10, 12));
    expect(stats.longestStreak, 7);
    expect(stats.currentStreak, 2);
    expect(earned(const [], sessions), contains('streak_7'));
  });

  test('hidden night owl requires a long enough late session', () {
    expect(earned(const [], [session(DateTime(2026, 3, 1, 1), minutes: 20)]), contains('night_owl'));
    expect(earned(const [], [session(DateTime(2026, 3, 1, 1), minutes: 5)]), isNot(contains('night_owl')));
  });

  test('already unlocked achievements are not reported again', () {
    final stats = ReadingStats([book('X')], const []);
    expect(newlyEarned(stats, {'first_book'}).map((a) => a.id), isNot(contains('first_book')));
  });

  test('every reward id points to an existing item', () {
    for (final a in achievementCatalog) {
      for (final r in a.rewards) {
        expect(unlockerOf(r.type, r.id), isNotNull, reason: '${a.id} -> ${r.id}');
        final exists = switch (r.type) {
          RewardType.appTheme => BuiltinThemes.all.any((t) => t.id == r.id),
          RewardType.typography => BuiltinTypography.byId(r.id) != null,
          RewardType.frame => BuiltinFrames.all.any((f) => f.id == r.id),
          RewardType.readerFont => ReaderFonts.rewards[r.id] == a.id,
        };
        expect(exists, isTrue, reason: '${a.id} rewards missing ${r.type.name} "${r.id}"');
      }
    }
    expect(achievementCatalog.map((a) => a.id).toSet().length, achievementCatalog.length, reason: 'ids are unique');
  });

  test('reader level grows with XP', () {
    expect(ReadingStats.levelForXp(0), 1);
    expect(ReadingStats.levelForXp(ReadingStats.xpForLevel(5)), 5);
  });
}
