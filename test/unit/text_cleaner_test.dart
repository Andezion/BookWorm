import 'package:flutter_test/flutter_test.dart';
import 'package:readstuff/domain/models/book_document.dart';
import 'package:readstuff/domain/services/text_cleaner.dart';

String cleanPara(String text) =>
    (TextCleaner.cleanBlocks([ParagraphBlock.text(text)]).single as ParagraphBlock).plainText;

void main() {
  group('inline cleanup', () {
    test('collapses spaces, tabs and typographic spaces', () {
      expect(cleanPara('Hello   \t world\u2003again'), 'Hello world again');
    });

    test('removes soft hyphens, zero-width spaces and BOMs', () {
      expect(cleanPara('\uFEFFpro\u00ADgram\u200Bming'), 'programming');
    });

    test('no space before punctuation, none inside brackets', () {
      expect(cleanPara('Well , I said ( quietly ) : yes !'), 'Well, I said (quietly): yes!');
      expect(cleanPara('Он сказал « привет » .'), 'Он сказал «привет».');
    });

    test('adds a missing space after a comma between words', () {
      expect(cleanPara('one,two;three'), 'one, two; three');
      expect(cleanPara('3,14 stays'), '3,14 stays');
    });

    test('joins words split by hard-wrap hyphenation', () {
      expect(cleanPara('Это было сло- во и ещё одно'), 'Это было слово и ещё одно');
      expect(cleanPara('hyphen- ation'), 'hyphenation');
      
      expect(cleanPara('пред- и послевоенный'), 'пред- и послевоенный');
    });

    test('spaced hyphens become em dashes, also in dialogue', () {
      expect(cleanPara('- Привет - сказал он'), '— Привет — сказал он');
      expect(cleanPara('word--word'), 'word—word');
      expect(cleanPara('well-known'), 'well-known');
    });

    test('blank lines inside a paragraph are collapsed', () {
      expect(cleanPara('line one  \n\n\n  line two'), 'line one\nline two');
    });
  });

  group('block cleanup', () {
    test('drops empty paragraphs, page numbers and dangling separators', () {
      final out = TextCleaner.cleanBlocks([
        const SeparatorBlock(),
        ParagraphBlock.text('   '),
        ParagraphBlock.text('Text'),
        ParagraphBlock.text('- 12 -'),
        const SeparatorBlock(),
        const SeparatorBlock(),
        ParagraphBlock.text('More'),
        const SeparatorBlock(),
      ]);
      expect(out.map((b) => b.runtimeType.toString()), ['ParagraphBlock', 'SeparatorBlock', 'ParagraphBlock']);
    });

    test('drops a paragraph that repeats the heading', () {
      final out = TextCleaner.cleanBlocks([
        const HeadingBlock('Chapter  1'),
        ParagraphBlock.text('CHAPTER 1'),
        ParagraphBlock.text('Story'),
      ]);
      expect(out, hasLength(2));
      expect((out.first as HeadingBlock).text, 'Chapter 1');
    });

    test('fixes whitespace across inline runs and keeps styles', () {
      final out = TextCleaner.cleanBlocks([
        ParagraphBlock([const InlineRun('  Hello  '), const InlineRun(' bold ', bold: true), const InlineRun(' , end ')]),
      ]).single as ParagraphBlock;
      expect(out.plainText, 'Hello bold, end');
      expect(out.runs[1].bold, isTrue);
    });
  });

  test('document cleanup keeps chapter count stable', () {
    final doc = BookDocument(
      chapters: [
        DocChapter(title: '  One ', blocks: [ParagraphBlock.text('a  b')]),
        DocChapter(title: 'Two', blocks: []),
      ],
    );
    final clean = TextCleaner.clean(doc);
    expect(clean.chapters, hasLength(2));
    expect(clean.chapters.first.title, 'One');
  });
}
