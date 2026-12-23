import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

class LibraryRepository {
  LibraryRepository(this.db);

  final AppDatabase db;

  Stream<List<Book>> watchBooks() =>
      (db.select(db.books)..orderBy([(b) => OrderingTerm.desc(b.addedAt)])).watch();

  Stream<Book?> watchBook(int id) => (db.select(db.books)..where((b) => b.id.equals(id))).watchSingleOrNull();

  Future<Book?> getBook(int id) => (db.select(db.books)..where((b) => b.id.equals(id))).getSingleOrNull();

  Future<List<Book>> allBooks() => db.select(db.books).get();

  Future<Book?> findByHash(String hash) =>
      (db.select(db.books)..where((b) => b.fileHash.equals(hash))).getSingleOrNull();

  Future<int> insertBook(BooksCompanion book) => db.into(db.books).insert(book);

  Future<void> updateBook(int id, BooksCompanion changes) =>
      (db.update(db.books)..where((b) => b.id.equals(id))).write(changes);

  Future<void> deleteBook(int id) => (db.delete(db.books)..where((b) => b.id.equals(id))).go();

  Future<void> saveProgress(int id, {required double progress, required String position}) {
    final clamped = progress.clamp(0.0, 1.0);
    return updateBook(
      id,
      BooksCompanion(
        progress: Value(clamped),
        position: Value(position),
        lastOpenedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setStatus(int id, ReadingStatus status) => updateBook(
    id,
    BooksCompanion(
      status: Value(status),
      finishedAt: Value(status == ReadingStatus.finished ? DateTime.now() : null),
      progress: status == ReadingStatus.finished ? const Value(1.0) : const Value.absent(),
    ),
  );

  Stream<List<BookCollection>> watchCollections() =>
      (db.select(db.bookCollections)..orderBy([(c) => OrderingTerm.asc(c.name)])).watch();

  Stream<List<CollectionEntry>> watchCollectionEntries() => db.select(db.collectionEntries).watch();

  Future<int> createCollection(String name) =>
      db.into(db.bookCollections).insert(BookCollectionsCompanion.insert(name: name, createdAt: DateTime.now()));

  Future<void> renameCollection(int id, String name) =>
      (db.update(db.bookCollections)..where((c) => c.id.equals(id))).write(BookCollectionsCompanion(name: Value(name)));

  Future<void> deleteCollection(int id) => (db.delete(db.bookCollections)..where((c) => c.id.equals(id))).go();

  Future<void> setInCollection(int collectionId, int bookId, bool inside) async {
    if (inside) {
      await db
          .into(db.collectionEntries)
          .insert(
            CollectionEntriesCompanion.insert(collectionId: collectionId, bookId: bookId),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      await (db.delete(
        db.collectionEntries,
      )..where((e) => e.collectionId.equals(collectionId) & e.bookId.equals(bookId))).go();
    }
  }
}
