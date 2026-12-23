import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/parsers/format_handler.dart';
import '../../domain/models/book_document.dart';
import '../../domain/models/book_metadata.dart';
import '../../domain/services/text_cleaner.dart';
import '../compression/compression.dart';

class CachedDocument {
  CachedDocument(this.document, this.resourceFiles);

  final BookDocument document;

  final Map<String, String> resourceFiles;
}

class BookStorage {
  BookStorage._(this.root);

  final Directory root;

  static const _codec = GzipCodec();
  static const defaultCacheLimitBytes = 300 * 1024 * 1024;

  static Future<BookStorage> open() async {
    final docs = await getApplicationDocumentsDirectory();
    return BookStorage.at(Directory(p.join(docs.path, 'readstuff')));
  }

  static Future<BookStorage> at(Directory root) async {
    final storage = BookStorage._(root);
    for (final d in [storage.booksDir, storage.coversDir, storage.cacheDir, storage.avatarsDir, storage.tmpDir]) {
      await d.create(recursive: true);
    }
    return storage;
  }

  Directory get booksDir => Directory(p.join(root.path, 'books'));
  Directory get coversDir => Directory(p.join(root.path, 'covers'));
  Directory get cacheDir => Directory(p.join(root.path, 'cache'));
  Directory get avatarsDir => Directory(p.join(root.path, 'avatars'));
  Directory get tmpDir => Directory(p.join(root.path, 'tmp'));

  File bookFile(String fileName) => File(p.join(booksDir.path, fileName));
  File coverFile(String fileName) => File(p.join(coversDir.path, fileName));
  Directory _bookCache(String hash) => Directory(p.join(cacheDir.path, hash));

  File tempFile() => File(p.join(tmpDir.path, '${DateTime.now().microsecondsSinceEpoch}.part'));

  Future<String?> saveCover(String hash, Uint8List bytes, {bool custom = false}) async {
    final jpeg = await Isolate.run(() {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      final resized = decoded.width > 420 ? img.copyResize(decoded, width: 420) : decoded;
      return img.encodeJpg(resized, quality: 85);
    });
    if (jpeg == null) return null;
    final name = custom ? '${hash}_${DateTime.now().millisecondsSinceEpoch}.jpg' : '$hash.jpg';
    await coverFile(name).writeAsBytes(jpeg, flush: true);
    return name;
  }

  Future<void> deleteCover(String name) async {
    final f = coverFile(name);
    if (await f.exists()) await f.delete();
  }

  Future<String> saveAvatar(Uint8List bytes) async {
    final jpeg = await Isolate.run(() {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return bytes;
      return img.encodeJpg(img.copyResizeCropSquare(decoded, size: 384), quality: 88);
    });
    final file = File(p.join(avatarsDir.path, 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg'));
    await file.writeAsBytes(jpeg, flush: true);
    return file.path;
  }

  Future<int> buildDocumentCache(String hash, String fileName, BookFormat format) async {
    return _parseAndCache(bookFile(fileName).path, _bookCache(hash).path, format);
  }

  static Future<int> _parseAndCache(String source, String dir, BookFormat format) => Isolate.run(() async {
    final parsed = await FormatRegistry.handlerFor(format).parse(source);
    final doc = TextCleaner.clean(parsed);
    _writeCache(Directory(dir), doc);
    return doc.totalChars;
  });

  static Future<(BookDocument, Map<String, String>)?> _readCache(String path) => Isolate.run(() {
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      final json = jsonDecode(utf8.decode(_codec.decompress(file.readAsBytesSync()))) as Map<String, Object?>;
      final docJson = json['doc']! as Map<String, Object?>;
      if (docJson['v'] != BookDocument.version) return null;
      final res = (json['res'] as Map).map((k, v) => MapEntry(k as String, p.join(p.dirname(path), v as String)));
      return (BookDocument.fromJson(docJson), res);
    } on Object {
      return null;
    }
  });

  Future<CachedDocument> loadDocument(String hash, String fileName, BookFormat format) async {
    final dir = _bookCache(hash);
    final docFile = File(p.join(dir.path, 'doc.json.gz'));
    var cached = await _readCache(docFile.path);
    if (cached == null) {
      await buildDocumentCache(hash, fileName, format);
      cached = await _readCache(docFile.path);
      if (cached == null) throw StateError('Could not parse the book file');
    }
    try {
      docFile.setLastModifiedSync(DateTime.now());
    } on FileSystemException {
      // not fatal
    }
    return CachedDocument(cached.$1, cached.$2);
  }

  static void _writeCache(Directory dir, BookDocument doc) {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final res = <String, String>{};
    var i = 0;
    for (final entry in doc.resources.entries) {
      final name = 'r${i++}.bin';
      File(p.join(dir.path, name)).writeAsBytesSync(entry.value);
      res[entry.key] = name;
    }
    final json = utf8.encode(jsonEncode({'doc': doc.toJson(), 'res': res}));
    File(p.join(dir.path, 'doc.json.gz')).writeAsBytesSync(_codec.compress(json), flush: true);
  }

  Future<void> deleteBook({required String fileName, required String hash, String? cover}) async {
    for (final e in [bookFile(fileName), if (cover != null) coverFile(cover), _bookCache(hash)]) {
      if (await e.exists()) await e.delete(recursive: true);
    }
  }

  Future<int> cacheSizeBytes() async => _dirSize(cacheDir);

  Future<int> librarySizeBytes() async => await _dirSize(booksDir) + await _dirSize(coversDir);

  Future<void> clearCache() async {
    await for (final e in cacheDir.list()) {
      await e.delete(recursive: true);
    }
  }

  Future<void> trimCache({int maxBytes = defaultCacheLimitBytes}) async {
    final entries = <(Directory, int, DateTime)>[];
    await for (final e in cacheDir.list()) {
      if (e is! Directory) continue;
      final doc = File(p.join(e.path, 'doc.json.gz'));
      final modified = doc.existsSync() ? doc.lastModifiedSync() : DateTime(2000);
      entries.add((e, await _dirSize(e), modified));
    }
    var total = entries.fold(0, (s, e) => s + e.$2);
    entries.sort((a, b) => a.$3.compareTo(b.$3));
    for (final (dir, size, _) in entries) {
      if (total <= maxBytes) break;
      await dir.delete(recursive: true);
      total -= size;
    }
  }

  Future<void> clearTemp() async {
    await for (final e in tmpDir.list()) {
      await e.delete(recursive: true);
    }
  }

  static Future<int> _dirSize(Directory dir) async {
    if (!await dir.exists()) return 0;
    var size = 0;
    await for (final e in dir.list(recursive: true)) {
      if (e is File) size += await e.length();
    }
    return size;
  }
}
