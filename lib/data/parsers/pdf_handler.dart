import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pdfrx/pdfrx.dart';

import '../../domain/models/book_document.dart';
import '../../domain/models/book_metadata.dart';
import 'format_handler.dart';
import 'txt_handler.dart';

class PdfHandler implements BookFormatHandler {
  @override
  BookFormat get format => BookFormat.pdf;

  @override
  Future<BookMetadata> readMetadata(String filePath) async {
    await pdfrxFlutterInitialize();
    final doc = await PdfDocument.openFile(filePath);
    try {
      return BookMetadata(
        title: titleFromFileName(filePath),
        pageCount: doc.pages.length,
        cover: doc.pages.isEmpty ? null : await _renderCover(doc.pages.first),
      );
    } finally {
      await doc.dispose();
    }
  }

  Future<Uint8List?> _renderCover(PdfPage page) async {
    const targetWidth = 480.0;
    final scale = targetWidth / page.width;
    final rendered = await page.render(
      fullWidth: targetWidth,
      fullHeight: page.height * scale,
      backgroundColor: 0xffffffff,
    );
    if (rendered == null) return null;
    try {
      final image = await rendered.createImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return png?.buffer.asUint8List();
    } finally {
      rendered.dispose();
    }
  }

  @override
  Future<BookDocument> parse(String filePath) =>
      throw UnsupportedFormatException('PDF is rendered directly and has no reflowable document');
}
