import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

enum ReadingStatus { notStarted, reading, finished }

class Books extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get author => text().withDefault(const Constant(''))();
  TextColumn get description => text().nullable()();
  IntColumn get year => integer().nullable()();

  TextColumn get genres => text().withDefault(const Constant(''))();
  TextColumn get language => text().nullable()();
  TextColumn get seriesName => text().nullable()();
  RealColumn get seriesIndex => real().nullable()();

  TextColumn get workKey => text().nullable()();

  TextColumn get format => text()();

  TextColumn get fileName => text()();
  TextColumn get fileHash => text().unique()();
  IntColumn get fileSize => integer()();
  TextColumn get coverFile => text().nullable()();

  IntColumn get pageCount => integer().withDefault(const Constant(0))();

  RealColumn get progress => real().withDefault(const Constant(0))();

  TextColumn get position => text().nullable()();
  IntColumn get status => intEnum<ReadingStatus>().withDefault(const Constant(0))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get addedAt => dateTime()();
  DateTimeColumn get lastOpenedAt => dateTime().nullable()();
  DateTimeColumn get finishedAt => dateTime().nullable()();

  IntColumn get timesRead => integer().withDefault(const Constant(0))();
}

class BookCollections extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
}

class CollectionEntries extends Table {
  IntColumn get collectionId =>
      integer().references(BookCollections, #id, onDelete: KeyAction.cascade)();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {collectionId, bookId};
}

class ReadingSessions extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get bookId => integer()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime()();
  RealColumn get startProgress => real()();
  RealColumn get endProgress => real()();
  IntColumn get pagesRead => integer()();
  IntColumn get durationSeconds => integer()();
}

class Bookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();
  TextColumn get position => text()();
  RealColumn get progress => real()();
  TextColumn get label => text()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

class UnlockedAchievements extends Table {
  TextColumn get achievementId => text()();
  DateTimeColumn get unlockedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {achievementId};
}

class KeyValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Books,
    BookCollections,
    CollectionEntries,
    ReadingSessions,
    Bookmarks,
    UnlockedAchievements,
    KeyValues,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(books, books.timesRead);
        await customStatement('UPDATE books SET times_read = 1 WHERE status = ${ReadingStatus.finished.index}');
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static QueryExecutor _openConnection() => driftDatabase(name: 'readstuff');
}
