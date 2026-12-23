import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readstuff/domain/models/book_document.dart';
import 'package:readstuff/domain/models/settings.dart';
import 'package:readstuff/features/reader/block_style.dart';
import 'package:readstuff/features/reader/paginator.dart';

void main() {
  final style = ReaderStyle(
    settings: const ReaderSettings(fontFamily: 'TestOnlyFont', fontSize: 16),
    foreground: Colors.black,
    accent: Colors.blue,
    textScaler: TextScaler.noScaling,
  );

  final words = List.generate(1200, (i) => 'word$i').join(' ');
  final chapter = DocChapter(
    title: 'Long',
    blocks: [
      const HeadingBlock('Long chapter'),
      ParagraphBlock([InlineRun(words.substring(0, 3000)), InlineRun(words.substring(3000), italic: true)]),
      const ImageBlock('pic'),
      ParagraphBlock.text('After the image.'),
    ],
  );

  test('splits long paragraphs across pages without losing text', () {
    final pages = paginateChapter(chapter, const Size(360, 560), style);
    expect(pages.length, greaterThan(3));

    final text = pages
        .expand((p) => p.blocks)
        .whereType<ParagraphBlock>()
        .map((b) => b.plainText)
        .join();
    expect(text.replaceAll(' ', ''), '${words}After the image.'.replaceAll(' ', ''));
  });

  test('images get their own page and offsets increase monotonically', () {
    final pages = paginateChapter(chapter, const Size(360, 560), style);
    expect(pages.where((p) => p.isImagePage).length, 1);
    for (var i = 1; i < pages.length; i++) {
      expect(pages[i].startOffset, greaterThan(pages[i - 1].startOffset));
    }
  });

  test('every page fits the available height', () {
    const size = Size(360, 560);
    final pages = paginateChapter(chapter, size, style);
    for (final page in pages.where((p) => !p.isImagePage)) {
      var h = 0.0;
      for (final b in page.blocks) {
        final tp = style.painterFor(b, size.width);
        h += tp.height + style.paddingFor(b).vertical;
        tp.dispose();
      }
      expect(h, lessThanOrEqualTo(size.height));
    }
  });

  test('pageForOffset finds the page containing a character', () {
    final pages = paginateChapter(chapter, const Size(360, 560), style);
    final target = pages[2].startOffset + 5;
    expect(pageForOffset(pages, target), 2);
    expect(pageForOffset(pages, 0), 0);
  });
}
