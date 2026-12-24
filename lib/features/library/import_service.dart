import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../../core/cryptography/hashing.dart';
import '../../core/database/app_database.dart';
import '../../core/storage/book_storage.dart';
import '../../data/parsers/format_handler.dart';
import '../../data/parsers/txt_handler.dart' show titleFromFileName;
import '../../data/repositories/library_repository.dart';
import '../../domain/models/book_metadata.dart';
import '../../domain/services/known_works.dart';
import '../../domain/services/text_cleaner.dart';

class ImportReport {
  final List<String> added = [];
  final List<int> addedIds = [];
  final List<String> duplicates = [];
  final Map<String, String> failed = {};

  String get summary {
    final parts = [
      if (added.isNotEmpty) '${added.length} added',
      if (duplicates.isNotEmpty) '${duplicates.length} already in library',
      if (failed.isNotEmpty) '${failed.length} failed',
    ];
    return parts.isEmpty ? 'Nothing imported' : parts.join(' · ');
  }
}

class ImportService {
  ImportService({required this.storage, required this.library});

  final BookStorage storage;
  final LibraryRepository library;

  Future<ImportReport> pickAndImport({void Function(int done, int total, String name)? onProgress}) async {
    final files = await FilePicker.pickFiles(dialogTitle: 'Choose books');
    return importPlatformFiles(files, onProgress: onProgress);
  }

  Future<ImportReport> importPlatformFiles(
    List<PlatformFile> files, {
    void Function(int done, int total, String name)? onProgress,
  }) async {
    final report = ImportReport();
    for (final (i, file) in files.indexed) {
      onProgress?.call(i, files.length, file.name);
      try {
        await _importOne(file.name, file.readAsByteStream(), report);
      } catch (e) {
        report.failed[file.name] = e.toString();
      }
    }
    onProgress?.call(files.length, files.length, '');
    await storage.clearTemp();
    return report;
  }

  Future<void> importFile(File file, ImportReport report) =>
      _importOne(p.basename(file.path), file.openRead(), report);

  Future<void> _importOne(String name, Stream<List<int>> data, ImportReport report) async {
    final lower = name.toLowerCase();
    final ext = lower.endsWith('.fb2.zip') ? 'fb2.zip' : p.extension(lower).replaceFirst('.', '');
    if (ext.isNotEmpty && !FormatRegistry.supportedExtensions.contains(ext.split('.').last)) {
      throw UnsupportedFormatException('Unsupported file type .$ext');
    }

    final temp = storage.tempFile();
    final hash = await copyWithSha256(data, temp);
    if (await library.findByHash(hash) != null) {
      report.duplicates.add(name);
      await temp.delete();
      return;
    }

    final format = await FormatRegistry.detect(temp.path, originalName: name);
    final fileName = '$hash.${ext.isEmpty ? format.name : ext}';
    final stored = await temp.rename(storage.bookFile(fileName).path);
    final size = await stored.length();

    try {
      final meta = format == BookFormat.pdf
          ? await FormatRegistry.handlerFor(format).readMetadata(stored.path)
          : await _readMetadataInIsolate(format, stored.path);

      final fromStoredName = meta.title == 'Untitled' || meta.title == titleFromFileName(stored.path);
      final rawTitle = fromStoredName ? titleFromFileName(name) : meta.title;
      final title = TextCleaner.cleanLine(rawTitle).isEmpty ? rawTitle : TextCleaner.cleanLine(rawTitle);
      final cover = meta.cover == null ? null : await storage.saveCover(hash, meta.cover!);

      var pages = meta.pageCount ?? 0;
      if (format.reflowable) {
        final chars = await storage.buildDocumentCache(hash, fileName, format);
        if (format != BookFormat.cbz) pages = estimatePages(chars);
      }

      final normalisedAuthor = TextCleaner.cleanLine(meta.author);
      final description = meta.description == null ? null : TextCleaner.cleanMultiline(meta.description!);
      final workKey =
          recogniseKnownWorkFrom(title: title, seriesName: meta.seriesName, seriesIndex: meta.seriesIndex) ??
          _workKey(normalisedAuthor, meta.seriesName, meta.seriesIndex, title);
      final id = await library.insertBook(
        BooksCompanion.insert(
          title: title,
          author: Value(normalisedAuthor),
          description: Value(description == null || description.isEmpty ? null : description),
          year: Value(meta.year),
          genres: Value(meta.genres.join(', ')),
          language: Value(_normaliseLanguage(meta.language)),
          seriesName: Value(meta.seriesName),
          seriesIndex: Value(meta.seriesIndex),
          workKey: Value(workKey),
          format: format.name,
          fileName: fileName,
          fileHash: hash,
          fileSize: size,
          coverFile: Value(cover),
          pageCount: Value(pages),
          addedAt: DateTime.now(),
        ),
      );
      report.added.add(title);
      report.addedIds.add(id);
    } catch (_) {
      await storage.deleteBook(fileName: fileName, hash: hash);
      rethrow;
    }
  }

  static Future<BookMetadata> _readMetadataInIsolate(BookFormat format, String path) =>
      Isolate.run(() => FormatRegistry.handlerFor(format).readMetadata(path));

  static String _workKey(String author, String? series, double? index, String title) {
    if (series != null && index != null) return 'series:${series.toLowerCase().trim()}#$index';
    return 'title:${title.toLowerCase().trim()}|${author.toLowerCase()}';
  }

  static String? _normaliseLanguage(String? lang) {
    if (lang == null || lang.trim().isEmpty) return null;
    return lang.trim().toLowerCase().split(RegExp('[-_]')).first;
  }
}
