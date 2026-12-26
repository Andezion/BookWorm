import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

class ReadingRepository {
  ReadingRepository(this.db);

  final AppDatabase db;

  Stream<List<ReadingSession>> watchSessions() =>
      (db.select(db.readingSessions)..orderBy([(s) => OrderingTerm.asc(s.startedAt)])).watch();

  Future<List<ReadingSession>> allSessions() =>
      (db.select(db.readingSessions)..orderBy([(s) => OrderingTerm.asc(s.startedAt)])).get();

  Future<void> addSession({
    required int bookId,
    required DateTime startedAt,
    required DateTime endedAt,
    required double startProgress,
    required double endProgress,
    required int pagesRead,
  }) => db
      .into(db.readingSessions)
      .insert(
        ReadingSessionsCompanion.insert(
          bookId: bookId,
          startedAt: startedAt,
          endedAt: endedAt,
          startProgress: startProgress,
          endProgress: endProgress,
          pagesRead: pagesRead,
          durationSeconds: endedAt.difference(startedAt).inSeconds,
        ),
      );

  Future<void> resetStatistics() => db.transaction(() async {
    await db.delete(db.readingSessions).go();
    await (db.update(db.books)..where((b) => b.status.equalsValue(ReadingStatus.finished))).write(
      const BooksCompanion(status: Value(ReadingStatus.notStarted), progress: Value(0), position: Value(null)),
    );
    await db.update(db.books).write(const BooksCompanion(timesRead: Value(0), finishedAt: Value(null)));
  });

  Stream<List<Bookmark>> watchBookmarks(int bookId) =>
      (db.select(db.bookmarks)
            ..where((b) => b.bookId.equals(bookId))
            ..orderBy([(b) => OrderingTerm.asc(b.progress)]))
          .watch();

  Future<void> addBookmark({
    required int bookId,
    required String position,
    required double progress,
    required String label,
    String? note,
  }) => db
      .into(db.bookmarks)
      .insert(
        BookmarksCompanion.insert(
          bookId: bookId,
          position: position,
          progress: progress,
          label: label,
          note: Value(note),
          createdAt: DateTime.now(),
        ),
      );

  Future<void> updateBookmarkNote(int id, String? note) =>
      (db.update(db.bookmarks)..where((b) => b.id.equals(id))).write(BookmarksCompanion(note: Value(note)));

  Future<void> deleteBookmark(int id) => (db.delete(db.bookmarks)..where((b) => b.id.equals(id))).go();

  Stream<List<UnlockedAchievement>> watchUnlocked() => db.select(db.unlockedAchievements).watch();

  Future<Set<String>> unlockedIds() async =>
      (await db.select(db.unlockedAchievements).get()).map((a) => a.achievementId).toSet();

  Future<void> unlock(Iterable<String> ids) => db.batch((b) {
    final now = DateTime.now();
    b.insertAll(db.unlockedAchievements, [
      for (final id in ids) UnlockedAchievementsCompanion.insert(achievementId: id, unlockedAt: now),
    ], mode: InsertMode.insertOrIgnore);
  });
}
