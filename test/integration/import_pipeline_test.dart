import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readstuff/core/database/app_database.dart';
import 'package:readstuff/core/storage/book_storage.dart';
import 'package:readstuff/data/repositories/library_repository.dart';
import 'package:readstuff/domain/models/book_document.dart';
import 'package:readstuff/domain/models/book_metadata.dart';
import 'package:readstuff/features/library/import_service.dart';

import '../helpers/sample_books.dart';

void main() {
  late Directory tmp;
  late AppDatabase db;
  late BookStorage storage;
  late LibraryRepository library;
  late ImportService service;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('readstuff_it');
    db = AppDatabase(NativeDatabase.memory());
    storage = await BookStorage.at(Directory('${tmp.path}/data'));
    library = LibraryRepository(db);
    service = ImportService(storage: storage, library: library);
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  test('imports EPUB, FB2 and TXT; rejects duplicates and unsupported files', () async {
    final report = ImportReport();
    final epub = SampleBooks.epub();
    await service.importFile(await SampleBooks.write(tmp, 'dune.epub', epub), report);
    await service.importFile(await SampleBooks.write(tmp, 'hp.fb2', utf8.encode(SampleBooks.fb2)), report);
    await service.importFile(await SampleBooks.write(tmp, 'notes.txt', utf8.encode(SampleBooks.txt)), report);
    
    await service.importFile(await SampleBooks.write(tmp, 'copy.epub', epub), report);

    expect(report.added, ['Dune', 'Гарри Поттер и философский камень', 'notes']);
    expect(report.duplicates, ['copy.epub']);

    final books = await library.allBooks();
    final dune = books.firstWhere((b) => b.title == 'Dune');
    expect(dune.format, BookFormat.epub.name);
    expect(dune.seriesName, 'Dune');
    expect(dune.language, 'en');
    expect(dune.pageCount, greaterThan(0));
    expect(dune.workKey, 'series:dune#1.0');
    expect(storage.bookFile(dune.fileName).existsSync(), isTrue);

    final cached = await storage.loadDocument(dune.fileHash, dune.fileName, BookFormat.epub);
    expect(cached.document.chapters.length, 2);
    final image = cached.document.chapters.first.blocks.whereType<ImageBlock>().single;
    expect(File(cached.resourceFiles[image.resourceId]!).existsSync(), isTrue);

    await storage.clearCache();
    final rebuilt = await storage.loadDocument(dune.fileHash, dune.fileName, BookFormat.epub);
    expect(rebuilt.document.totalChars, cached.document.totalChars);
  });

  test('unsupported extension fails without leaving files behind', () async {
    final report = ImportReport();
    await expectLater(
      service.importFile(await SampleBooks.write(tmp, 'virus.exe', [0, 1, 2, 3]), report),
      throwsA(anything),
    );
    expect(await library.allBooks(), isEmpty);
    expect(storage.booksDir.listSync(), isEmpty);
  });

  test('progress and status persist', () async {
    final report = ImportReport();
    await service.importFile(await SampleBooks.write(tmp, 'notes.txt', utf8.encode(SampleBooks.txt)), report);
    final book = (await library.allBooks()).single;
    await library.saveProgress(book.id, progress: 0.42, position: '{"c":1,"o":10}');
    await library.setStatus(book.id, ReadingStatus.finished);
    final updated = (await library.getBook(book.id))!;
    expect(updated.progress, 1.0);
    expect(updated.position, '{"c":1,"o":10}');
    expect(updated.finishedAt, isNotNull);
  });
}
