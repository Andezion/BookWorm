import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../../domain/models/book_document.dart';
import '../../domain/models/book_metadata.dart';
import 'format_handler.dart';
import 'text_decoding.dart';

class TxtHandler implements BookFormatHandler {
  @override
  BookFormat get format => BookFormat.txt;

  @override
  Future<BookMetadata> readMetadata(String filePath) async => BookMetadata(title: titleFromFileName(filePath));

  @override
  Future<BookDocument> parse(String filePath) async => parseText(decodeText(await File(filePath).readAsBytes()));

  static final _chapterLine = RegExp(
    r'^\s*((chapter|part|book|prologue|epilogue|глава|часть|книга|розділ|пролог|эпилог)(\s+[\w\dIVXLC]+.*)?|[IVXLC]+\.?|\d{1,3}\.?)\s*$',
    caseSensitive: false,
    unicode: true,
  );

  static final _indent = RegExp(r'^[ \t\u00A0\u3000]');
  static final _sentenceEnd = RegExp(r'[.!?…:;"»”)\]]$');

  static const maxParagraph = 3000;

  static bool _isHeading(String line) => line.length < 80 && _chapterLine.hasMatch(line);

  static BookDocument parseText(String text) {
    final lines = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    final chapters = <DocChapter>[];
    var current = <DocBlock>[];
    String? currentTitle;

    void close() {
      if (current.isEmpty) return;
      chapters.add(DocChapter(title: currentTitle ?? 'Part ${chapters.length + 1}', blocks: current));
      current = [];
      currentTitle = null;
    }

    for (final para in splitParagraphs(lines)) {
      if (_isHeading(para)) {
        close();
        currentTitle = para;
        current.add(HeadingBlock(para, level: 2));
        continue;
      }
      for (final piece in _capLength(para)) {
        current.add(ParagraphBlock.text(piece));
      }
      if (current.length >= 300 && currentTitle == null) close();
    }
    close();
    if (chapters.isEmpty) {
      chapters.add(DocChapter(title: 'Text', blocks: [ParagraphBlock.text('(empty)')]));
    }
    return BookDocument(chapters: chapters);
  }

  static List<String> splitParagraphs(List<String> lines) {
    final nonEmpty = lines.where((l) => l.trim().isNotEmpty).toList();
    if (nonEmpty.isEmpty) return const [];

    final blankCount = lines.length - nonEmpty.length;
    final indentedCount = nonEmpty.where(_indent.hasMatch).length;
    final n = nonEmpty.length;

    final byBlank = blankCount >= n * 0.15;
    final byIndent = indentedCount >= n * 0.05 && indentedCount <= n * 0.9;

    var wrapWidth = 0;
    if (!byBlank && !byIndent) {
      final lengths = nonEmpty.map((l) => l.trim().length).toList()..sort();
      final p90 = lengths[(lengths.length * 0.9).floor().clamp(0, lengths.length - 1)];
      final nearWidth = lengths.where((l) => l >= p90 * 0.75).length;
      if (p90 >= 40 && p90 <= 120 && nearWidth >= n * 0.6) wrapWidth = p90;
    }

    final out = <String>[];
    final buf = StringBuffer();
    void flush() {
      final s = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      if (s.isNotEmpty) out.add(s);
      buf.clear();
    }

    if (!byBlank && !byIndent && wrapWidth == 0) {
      for (final l in nonEmpty) {
        buf.write(l);
        flush();
      }
      return out;
    }

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) {
        if (byBlank || byIndent) flush();
        continue;
      }
      if (_isHeading(line)) {
        flush();
        buf.write(line);
        flush();
        continue;
      }
      if (byIndent && _indent.hasMatch(raw)) flush();
      if (buf.isNotEmpty) buf.write(' ');
      buf.write(line);
      if (wrapWidth > 0 && line.length < wrapWidth * 0.75 && _sentenceEnd.hasMatch(line)) flush();
    }
    flush();
    return out;
  }

  static List<String> _capLength(String text) {
    if (text.length <= maxParagraph) return [text];
    final pieces = <String>[];
    var rest = text;
    const target = maxParagraph ~/ 2;
    while (rest.length > maxParagraph) {
      var cut = -1;
      for (var i = target; i < math.min(rest.length - 1, maxParagraph); i++) {
        final c = rest[i];
        if ((c == '.' || c == '!' || c == '?' || c == '…') && rest[i + 1] == ' ') {
          cut = i + 1;
          break;
        }
      }
      if (cut < 0) cut = rest.indexOf(' ', target);
      if (cut < 0 || cut > maxParagraph) cut = target;
      pieces.add(rest.substring(0, cut).trim());
      rest = rest.substring(cut).trim();
    }
    if (rest.isNotEmpty) pieces.add(rest);
    return pieces;
  }
}

String titleFromFileName(String path) {
  var name = p.basename(path);
  while (p.extension(name).isNotEmpty) {
    name = p.basenameWithoutExtension(name);
  }
  name = name.replaceAll(RegExp(r'[_]+'), ' ').trim();
  return name.isEmpty ? 'Untitled' : name;
}
