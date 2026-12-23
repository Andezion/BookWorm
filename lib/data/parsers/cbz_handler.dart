import 'package:archive/archive_io.dart';
import 'package:collection/collection.dart';

import '../../domain/models/book_document.dart';
import '../../domain/models/book_metadata.dart';
import 'format_handler.dart';
import 'txt_handler.dart';

const _imageExtensions = ['.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp'];

bool _isImage(String name) => _imageExtensions.any(name.toLowerCase().endsWith);

class CbzHandler implements BookFormatHandler {
  @override
  BookFormat get format => BookFormat.cbz;

  @override
  Future<BookMetadata> readMetadata(String filePath) async {
    final input = InputFileStream(filePath);
    try {
      final pages = _pages(ZipDecoder().decodeStream(input));
      return BookMetadata(
        title: titleFromFileName(filePath),
        cover: pages.firstOrNull?.readBytes(),
        pageCount: pages.length,
        genres: const ['Comics'],
      );
    } finally {
      await input.close();
    }
  }

  @override
  Future<BookDocument> parse(String filePath) async {
    final input = InputFileStream(filePath);
    try {
      final pages = _pages(ZipDecoder().decodeStream(input));
      if (pages.isEmpty) throw UnsupportedFormatException('Archive contains no images');
      final resources = {for (final f in pages) f.name: f.readBytes()!};
      final chapters = [
        for (final (i, chunk) in pages.slices(20).indexed)
          DocChapter(title: 'Pages ${i * 20 + 1}–${i * 20 + chunk.length}', blocks: [
            for (final f in chunk) ImageBlock(f.name),
          ]),
      ];
      return BookDocument(chapters: chapters, resources: resources);
    } finally {
      await input.close();
    }
  }

  static List<ArchiveFile> _pages(Archive archive) =>
      archive.files.where((f) => f.isFile && _isImage(f.name)).sortedBy((f) => f.name.toLowerCase()).toList();
}

class ZipKind {
  static Future<BookFormat> detect(String filePath) async {
    final input = InputFileStream(filePath);
    try {
      final names = ZipDecoder().decodeStream(input).files.map((f) => f.name.toLowerCase()).toList();
      if (names.any((n) => n.endsWith('.opf')) || names.contains('mimetype')) return BookFormat.epub;
      if (names.any((n) => n.endsWith('.fb2'))) return BookFormat.fb2;
      if (names.any(_isImage)) return BookFormat.cbz;
      throw UnsupportedFormatException('ZIP archive does not contain a supported book');
    } finally {
      await input.close();
    }
  }
}
