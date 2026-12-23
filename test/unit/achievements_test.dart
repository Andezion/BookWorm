import 'package:flutter_test/flutter_test.dart';
import 'package:readstuff/core/database/app_database.dart';
import 'package:readstuff/domain/services/statistics.dart';
import 'package:readstuff/features/achievements/achievement_catalog.dart';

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
}) => Book(
  id: ++_id,
  title: title,
  author: author,
  genres: genres,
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
      }
    }
    expect(achievementCatalog.map((a) => a.id).toSet().length, achievementCatalog.length, reason: 'ids are unique');
  });

  test('reader level grows with XP', () {
    expect(ReadingStats.levelForXp(0), 1);
    expect(ReadingStats.levelForXp(ReadingStats.xpForLevel(5)), 5);
  });
}
