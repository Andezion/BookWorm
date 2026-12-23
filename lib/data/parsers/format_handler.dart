import 'dart:io';
import 'dart:typed_data';

import '../../domain/models/book_document.dart';
import '../../domain/models/book_metadata.dart';
import 'cbz_handler.dart';
import 'epub_handler.dart';
import 'fb2_handler.dart';
import 'html_handler.dart';
import 'pdf_handler.dart';
import 'txt_handler.dart';

abstract interface class BookFormatHandler {
  BookFormat get format;

  Future<BookMetadata> readMetadata(String filePath);

  Future<BookDocument> parse(String filePath);
}

class UnsupportedFormatException implements Exception {
  UnsupportedFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

class FormatRegistry {
  const FormatRegistry._();

  static const supportedExtensions = [
    'epub', 'pdf', 'fb2', 'zip', 'txt', 'html', 'htm', 'xhtml', 'cbz', //
  ];

  static BookFormatHandler handlerFor(BookFormat format) => switch (format) {
    BookFormat.epub => EpubHandler(),
    BookFormat.fb2 => Fb2Handler(),
    BookFormat.txt => TxtHandler(),
    BookFormat.html => HtmlHandler(),
    BookFormat.cbz => CbzHandler(),
    BookFormat.pdf => PdfHandler(),
  };

  static Future<BookFormat> detect(String filePath, {String? originalName}) async {
    final name = (originalName ?? filePath).toLowerCase();
    final head = await _readHead(filePath, 512);

    if (_startsWith(head, '%PDF')) return BookFormat.pdf;
    if (_startsWith(head, 'PK')) {
      if (name.endsWith('.epub')) return BookFormat.epub;
      if (name.endsWith('.cbz')) return BookFormat.cbz;
      if (name.endsWith('.fb2.zip')) return BookFormat.fb2;
      
      final ascii = String.fromCharCodes(head);
      if (ascii.contains('mimetypeapplication/epub+zip')) return BookFormat.epub;
      return ZipKind.detect(filePath);
    }
    final text = String.fromCharCodes(head.where((b) => b < 128)).toLowerCase();
    if (text.contains('<fictionbook')) return BookFormat.fb2;
    if (name.endsWith('.fb2')) return BookFormat.fb2;
    if (name.endsWith('.epub')) return BookFormat.epub;
    if (name.endsWith('.pdf')) return BookFormat.pdf;
    if (text.contains('<html') || text.contains('<!doctype html') || RegExp(r'\.x?html?$').hasMatch(name)) {
      return BookFormat.html;
    }
    if (name.endsWith('.txt') || !head.any((b) => b == 0)) return BookFormat.txt;
    throw UnsupportedFormatException('Unsupported file format: ${originalName ?? filePath}');
  }

  static bool _startsWith(Uint8List bytes, String prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix.codeUnitAt(i)) return false;
    }
    return true;
  }

  static Future<Uint8List> _readHead(String path, int count) async {
    final file = await File(path).open();
    try {
      return await file.read(count);
    } finally {
      await file.close();
    }
  }
}
