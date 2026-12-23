import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:readstuff/data/parsers/epub_handler.dart';
import 'package:readstuff/data/parsers/fb2_handler.dart';
import 'package:readstuff/data/parsers/format_handler.dart';
import 'package:readstuff/data/parsers/html_to_blocks.dart';
import 'package:readstuff/data/parsers/text_decoding.dart';
import 'package:readstuff/data/parsers/txt_handler.dart';
import 'package:readstuff/domain/models/book_document.dart';
import 'package:readstuff/domain/models/book_metadata.dart';

import '../helpers/sample_books.dart';

void main() {
  late Directory tmp;

  setUp(() async => tmp = await Directory.systemTemp.createTemp('readstuff_test'));
  tearDown(() async => tmp.delete(recursive: true));

  group('text decoding', () {
    test('decodes UTF-8 with BOM', () {
      final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('Привет')]);
      expect(decodeText(bytes), 'Привет');
    });

    test('falls back to Windows-1251 for invalid UTF-8', () {
      final bytes = Uint8List.fromList([0xCF, 0xF0, 0xE8, 0xE2, 0xE5, 0xF2, 0x2C, 0x20, 0xA8, 0xE6, 0x20, 0xB9, 0x31]);
      expect(decodeText(bytes), 'Привет, Ёж №1');
    });

    test('reads the XML declared encoding', () {
      final bytes = Uint8List.fromList(utf8.encode('<?xml version="1.0" encoding="windows-1251"?><a/>'));
      expect(xmlDeclaredEncoding(bytes), 'windows-1251');
    });
  });

  group('TXT', () {
    test('detects chapters and paragraphs', () {
      final doc = TxtHandler.parseText(SampleBooks.txt);
      expect(doc.chapters.map((c) => c.title), ['Chapter 1', 'Chapter 2']);
      expect(doc.chapters.first.blocks.whereType<ParagraphBlock>().length, 2);
    });

    test('indented paragraphs with few blank lines do not merge into one block', () {
      final body = List.generate(200, (i) => '    Paragraph $i starts here and\nwraps onto a second line.').join('\n');
      final doc = TxtHandler.parseText('Title\n\nAuthor\n\n$body');
      final paras = doc.chapters.expand((c) => c.blocks).whereType<ParagraphBlock>().toList();
      expect(paras.length, greaterThanOrEqualTo(200));
      expect(paras.map((p) => p.plainText), contains('Paragraph 5 starts here and wraps onto a second line.'));
    });

    test('caps huge paragraphs', () {
      final huge = List.filled(5000, 'Word word word.').join(' ');
      final doc = TxtHandler.parseText('a\n\n$huge\n\nb\n\nc');
      final longest = doc.chapters.expand((c) => c.blocks).map((b) => b.weight).reduce((a, b) => a > b ? a : b);
      expect(longest, lessThanOrEqualTo(TxtHandler.maxParagraph));
    });

    test('title from file name strips all extensions', () {
      expect(titleFromFileName('/a/b/My_Great_Book.fb2.zip'), 'My Great Book');
    });
  });

  group('HTML to blocks', () {
    test('keeps inline styles, headings, quotes and lists', () {
      final dom = html_parser.parse(
        '<body><h2>Title</h2><p>Hello <b>bold</b> and <em>it</em>.</p>'
        '<blockquote>Quote</blockquote><ul><li>Item</li></ul><hr/><script>x</script></body>',
      );
      final blocks = HtmlToBlocks().convert(dom.body!);
      expect(blocks[0], isA<HeadingBlock>().having((h) => h.level, 'level', 2));
      final p = blocks[1] as ParagraphBlock;
      expect(p.plainText, 'Hello bold and it.');
      expect(p.runs.where((r) => r.bold).single.text, 'bold');
      expect(p.runs.where((r) => r.italic).single.text, 'it');
      expect((blocks[2] as ParagraphBlock).style, ParagraphStyle.quote);
      expect((blocks[3] as ParagraphBlock).plainText, '•  Item');
      expect(blocks[4], isA<SeparatorBlock>());
      expect(blocks.length, 5, reason: 'script content must be dropped');
    });
  });

  group('FB2', () {
    test('metadata, series and chapters', () async {
      final file = await SampleBooks.write(tmp, 'hp.fb2', utf8.encode(SampleBooks.fb2));
      final handler = Fb2Handler();
      final meta = await handler.readMetadata(file.path);
      expect(meta.title, 'Гарри Поттер и философский камень');
      expect(meta.author, 'Joanne Rowling');
      expect(meta.year, 1997);
      expect(meta.language, 'ru');
      expect(meta.genres, ['Fantasy']);
      expect(meta.seriesName, 'Гарри Поттер');
      expect(meta.seriesIndex, 1);

      final doc = await handler.parse(file.path);
      expect(doc.chapters.length, 3); 
      expect(doc.chapters[1].title, 'Глава 1. Мальчик, который выжил');
      final para = doc.chapters[1].blocks.whereType<ParagraphBlock>().first;
      expect(para.runs.any((r) => r.italic && r.text == 'proud'), isTrue);
      expect(para.runs.any((r) => r.bold && r.text == 'perfectly normal'), isTrue);
      expect(doc.chapters[2].blocks.whereType<ParagraphBlock>().first.style, ParagraphStyle.quote);
    });

    test('format detection by content', () async {
      final file = await SampleBooks.write(tmp, 'noext', utf8.encode(SampleBooks.fb2));
      expect(await FormatRegistry.detect(file.path), BookFormat.fb2);
    });
  });

  group('EPUB', () {
    test('metadata from OPF incl. Calibre series', () async {
      final file = await SampleBooks.write(tmp, 'dune.epub', SampleBooks.epub());
      expect(await FormatRegistry.detect(file.path, originalName: 'dune.epub'), BookFormat.epub);
      final meta = await EpubHandler().readMetadata(file.path);
      expect(meta.title, 'Dune');
      expect(meta.author, 'Frank Herbert');
      expect(meta.year, 1965);
      expect(meta.language, 'en-US');
      expect(meta.genres, ['Science Fiction']);
      expect(meta.seriesName, 'Dune');
      expect(meta.seriesIndex, 1);
      expect(meta.description, 'Spice & sand.');
    });

    test('spine order, TOC titles, images resolved relative to chapter', () async {
      final file = await SampleBooks.write(tmp, 'dune.epub', SampleBooks.epub());
      final doc = await EpubHandler().parse(file.path);
      expect(doc.chapters.map((c) => c.title), ['Book One: Dune', "Book Two: Muad'Dib"]);
      final image = doc.chapters.first.blocks.whereType<ImageBlock>().single;
      expect(image.resourceId, 'OEBPS/images/map.png');
      expect(doc.resources.keys, ['OEBPS/images/map.png']);
      expect(doc.chapters.first.blocks.whereType<ParagraphBlock>().last.style, ParagraphStyle.quote);
    });

    test('detects an EPUB renamed to .zip', () async {
      final file = await SampleBooks.write(tmp, 'book.zip', SampleBooks.epub());
      expect(await FormatRegistry.detect(file.path, originalName: 'book.zip'), BookFormat.epub);
    });
  });
}
