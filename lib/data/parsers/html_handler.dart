import 'dart:io';

import 'package:html/parser.dart' as html_parser;

import '../../domain/models/book_document.dart';
import '../../domain/models/book_metadata.dart';
import 'format_handler.dart';
import 'html_to_blocks.dart';
import 'text_decoding.dart';
import 'txt_handler.dart';

class HtmlHandler implements BookFormatHandler {
  @override
  BookFormat get format => BookFormat.html;

  @override
  Future<BookMetadata> readMetadata(String filePath) async {
    final dom = html_parser.parse(decodeText(await File(filePath).readAsBytes()));
    final title = dom.querySelector('title')?.text.trim();
    final author = dom.querySelector('meta[name="author"]')?.attributes['content'];
    final description = dom.querySelector('meta[name="description"]')?.attributes['content'];
    return BookMetadata(
      title: (title == null || title.isEmpty) ? titleFromFileName(filePath) : title,
      author: author ?? '',
      description: description,
      language: dom.documentElement?.attributes['lang'],
    );
  }

  @override
  Future<BookDocument> parse(String filePath) async {
    final dom = html_parser.parse(decodeText(await File(filePath).readAsBytes()));
    final blocks = HtmlToBlocks().convert(dom.body ?? dom.documentElement!);
    return splitIntoChapters(blocks);
  }

  static BookDocument splitIntoChapters(List<DocBlock> blocks) {
    final chapters = <DocChapter>[];
    var current = <DocBlock>[];
    String? title;
    for (final b in blocks) {
      if (b is HeadingBlock && b.level <= 2 && current.isNotEmpty) {
        chapters.add(DocChapter(title: title ?? 'Part ${chapters.length + 1}', blocks: current));
        current = [];
        title = null;
      }
      if (b is HeadingBlock && title == null) title = b.text;
      current.add(b);
    }
    if (current.isNotEmpty) {
      chapters.add(DocChapter(title: title ?? 'Part ${chapters.length + 1}', blocks: current));
    }
    if (chapters.isEmpty) throw UnsupportedFormatException('HTML file has no readable content');
    return BookDocument(chapters: chapters);
  }
}
