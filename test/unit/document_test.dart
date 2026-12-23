import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:readstuff/core/compression/compression.dart';
import 'package:readstuff/domain/models/book_document.dart';

void main() {
  final doc = BookDocument(
    chapters: [
      DocChapter(
        title: 'One',
        blocks: [
          const HeadingBlock('One', level: 1),
          ParagraphBlock([const InlineRun('Hello '), const InlineRun('world', bold: true, italic: true)]),
          ParagraphBlock.text('Quoted', style: ParagraphStyle.quote),
          const ImageBlock('img/1.png', alt: 'pic'),
          const SeparatorBlock(),
        ],
      ),
    ],
  );

  test('JSON round trip keeps every block type and style', () {
    final restored = BookDocument.fromJson(jsonDecode(jsonEncode(doc.toJson())) as Map<String, Object?>);
    final blocks = restored.chapters.single.blocks;
    expect((blocks[0] as HeadingBlock).text, 'One');
    final p = blocks[1] as ParagraphBlock;
    expect(p.plainText, 'Hello world');
    expect(p.runs.last.bold && p.runs.last.italic, isTrue);
    expect((blocks[2] as ParagraphBlock).style, ParagraphStyle.quote);
    expect((blocks[3] as ImageBlock).alt, 'pic');
    expect(blocks[4], isA<SeparatorBlock>());
    expect(restored.totalChars, doc.totalChars);
  });

  test('splitAt splits across inline runs', () {
    final p = ParagraphBlock([const InlineRun('Hello '), const InlineRun('world', bold: true)]);
    final (head, tail) = p.splitAt(8);
    expect(head.plainText, 'Hello wo');
    expect(tail.plainText, 'rld');
    expect(head.runs.last.bold, isTrue);
    expect(tail.runs.single.bold, isTrue);
  });

  test('gzip codec round trip and actually compresses text', () {
    const codec = GzipCodec();
    final data = Uint8List.fromList(utf8.encode(jsonEncode(doc.toJson()) * 50));
    final packed = codec.compress(data);
    expect(codec.decompress(packed), data);
    expect(packed.length, lessThan(data.length ~/ 4));
  });

  test('already-compressed detection', () {
    expect(isAlreadyCompressed(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])), isTrue);
    expect(isAlreadyCompressed(Uint8List.fromList(utf8.encode('plain text'))), isFalse);
  });
}
