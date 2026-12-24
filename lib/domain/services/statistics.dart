import 'dart:math' as math;

import 'package:collection/collection.dart';

import '../../core/database/app_database.dart';

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

List<String> splitGenres(String genres) =>
    genres.split(',').map((g) => g.trim()).where((g) => g.isNotEmpty).toList();

List<String> splitAuthors(String author) =>
    author.split(RegExp(r',|;| & ')).map((a) => a.trim()).where((a) => a.isNotEmpty).toList();

String workOf(Book b) => b.workKey ?? 'book:${b.id}';

bool hasBeenRead(Book b) => b.status == ReadingStatus.finished || b.timesRead > 0;

class SeriesProgress {
  SeriesProgress(this.name, this.books);

  final String name;
  final List<Book> books;

  int get finished => books.where(hasBeenRead).length;
  double get fraction => books.isEmpty ? 0 : finished / books.length;
  String get author => books.map((b) => b.author).firstWhereOrNull((a) => a.isNotEmpty) ?? '';
}

class ReadingStats {
  ReadingStats(this.books, this.sessions, {DateTime? now}) : now = now ?? DateTime.now();

  final List<Book> books;
  final List<ReadingSession> sessions;
  final DateTime now;

  late final List<Book> finishedEditions = books.where(hasBeenRead).sortedBy((b) => b.finishedAt ?? b.addedAt);

  late final List<Book> finishedBooks = [
    for (final group in groupBy(finishedEditions, workOf).values) group.first,
  ].sortedBy((b) => b.finishedAt ?? b.addedAt);

  late final Map<String, int> timesReadByWork = {
    for (final e in groupBy(books, workOf).entries)
      e.key: e.value.fold(0, (a, b) => a + math.max(b.timesRead, b.status == ReadingStatus.finished ? 1 : 0)),
  };

  int worksReadInLanguages(int languages) => groupBy(finishedEditions.where((b) => b.language != null), workOf)
      .values
      .where((g) => g.map((b) => b.language).toSet().length >= languages)
      .length;

  late final int totalPages = sessions.fold(0, (s, x) => s + x.pagesRead);
  late final int totalSeconds = sessions.fold(0, (s, x) => s + x.durationSeconds);

  double get pagesPerHour => totalSeconds < 60 ? 0 : totalPages / (totalSeconds / 3600);

  late final Map<DateTime, int> pagesByDay = _groupByDay((s) => s.pagesRead);
  late final Map<DateTime, int> secondsByDay = _groupByDay((s) => s.durationSeconds);

  Map<DateTime, int> _groupByDay(int Function(ReadingSession) value) {
    final map = <DateTime, int>{};
    for (final s in sessions) {
      final d = dayOf(s.startedAt);
      map[d] = (map[d] ?? 0) + value(s);
    }
    return map;
  }

  late final Set<DateTime> activeDays = {
    for (final s in sessions)
      if (s.durationSeconds >= 60 || s.pagesRead > 0) dayOf(s.startedAt),
  };

  int get currentStreak {
    var day = dayOf(now);
    if (!activeDays.contains(day)) day = day.subtract(const Duration(days: 1));
    var streak = 0;
    while (activeDays.contains(day)) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  int get longestStreak {
    final days = activeDays.sorted((a, b) => a.compareTo(b));
    var best = 0, run = 0;
    DateTime? prev;
    for (final d in days) {
      run = (prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d) ? run + 1 : 1;
      best = math.max(best, run);
      prev = d;
    }
    return best;
  }

  int booksFinishedSince(DateTime from) => finishedBooks.where((b) => (b.finishedAt ?? b.addedAt).isAfter(from)).length;

  int get booksThisWeek => booksFinishedSince(dayOf(now).subtract(Duration(days: now.weekday - 1)));
  int get booksThisMonth => booksFinishedSince(DateTime(now.year, now.month));
  int get booksThisYear => booksFinishedSince(DateTime(now.year));

  int get pagesToday => pagesByDay[dayOf(now)] ?? 0;
  int get minutesToday => (secondsByDay[dayOf(now)] ?? 0) ~/ 60;

  Duration? get averageTimePerBook {
    if (finishedBooks.isEmpty) return null;
    final ids = finishedBooks.map((b) => b.id).toSet();
    final secs = sessions.where((s) => ids.contains(s.bookId)).fold(0, (a, s) => a + s.durationSeconds);
    return Duration(seconds: secs ~/ finishedBooks.length);
  }

  late final Map<String, int> genreCounts = _count(finishedBooks.expand((b) => splitGenres(b.genres)));
  late final Map<String, int> authorCounts = _count(finishedBooks.expand((b) => splitAuthors(b.author)));

  static Map<String, int> _count(Iterable<String> items) {
    final map = <String, int>{};
    for (final i in items) {
      map[i] = (map[i] ?? 0) + 1;
    }
    return Map.fromEntries(map.entries.sorted((a, b) => b.value.compareTo(a.value)));
  }

  late final List<SeriesProgress> series = groupBy(
    books.where((b) => (b.seriesName ?? '').isNotEmpty),
    (Book b) => b.seriesName!,
  ).entries.map((e) => SeriesProgress(e.key, sortSeries(e.value))).sortedBy((s) => s.name);

  Book? get longestFinished => finishedBooks.sortedBy<num>((b) => b.pageCount).lastOrNull;
  Book? get shortestFinished => finishedBooks.sortedBy<num>((b) => b.pageCount).firstOrNull;

  List<double> speedTrend({int weeks = 8}) {
    final start = dayOf(now).subtract(Duration(days: now.weekday - 1 + 7 * (weeks - 1)));
    final pages = List.filled(weeks, 0), secs = List.filled(weeks, 0);
    for (final s in sessions) {
      final idx = dayOf(s.startedAt).difference(start).inDays ~/ 7;
      if (idx < 0 || idx >= weeks) continue;
      pages[idx] += s.pagesRead;
      secs[idx] += s.durationSeconds;
    }
    return [for (var i = 0; i < weeks; i++) secs[i] < 60 ? 0 : pages[i] / (secs[i] / 3600)];
  }

  List<(DateTime, int)> pagesByMonth({int months = 6}) => [
    for (var i = months - 1; i >= 0; i--)
      (
        DateTime(now.year, now.month - i),
        sessions
            .where((s) => s.startedAt.year == DateTime(now.year, now.month - i).year &&
                s.startedAt.month == DateTime(now.year, now.month - i).month)
            .fold(0, (a, s) => a + s.pagesRead),
      ),
  ];

  int get xp => totalPages + finishedBooks.length * 100;
  int get level => levelForXp(xp);

  static int levelForXp(int xp) => (math.sqrt(xp / 50)).floor() + 1;
  static int xpForLevel(int level) => 50 * (level - 1) * (level - 1);
}

List<Book> sortSeries(List<Book> books) => books.sorted((a, b) {
  final c = (a.seriesIndex ?? 9999).compareTo(b.seriesIndex ?? 9999);
  return c != 0 ? c : (a.year ?? 0).compareTo(b.year ?? 0);
});
