import '../models/book_document.dart';

class TextCleaner {
  TextCleaner._();

  static BookDocument clean(BookDocument doc) => BookDocument(
    chapters: [
      for (final c in doc.chapters)
        DocChapter(title: _nonEmpty(cleanLine(c.title), c.title), blocks: cleanBlocks(c.blocks)),
    ],
    resources: doc.resources,
  );

  static String cleanLine(String text) =>
      _inline(text).replaceAll('\n', ' ').replaceAll(_multiSpace, ' ').trim();

  static String cleanMultiline(String text) => _inline(text).trim();

  static List<DocBlock> cleanBlocks(List<DocBlock> blocks) {
    final out = <DocBlock>[];
    String? lastHeading;
    for (final block in blocks) {
      switch (block) {
        case HeadingBlock(:final text, :final level):
          final clean = cleanLine(text);
          if (clean.isEmpty) continue;
          if (lastHeading != null && out.last is HeadingBlock && _same(clean, lastHeading)) continue;
          out.add(HeadingBlock(clean, level: level));
          lastHeading = clean;
        case ParagraphBlock():
          final clean = _paragraph(block);
          if (clean == null) continue;
          
          if (out.lastOrNull is HeadingBlock && _same(clean.plainText, lastHeading!)) continue;
          out.add(clean);
        case SeparatorBlock():
          if (out.isEmpty || out.last is SeparatorBlock) continue;
          out.add(block);
        case ImageBlock():
          out.add(block);
      }
    }
    while (out.lastOrNull is SeparatorBlock) {
      out.removeLast();
    }
    return out;
  }

  static ParagraphBlock? _paragraph(ParagraphBlock p) {
    var runs = [
      for (final r in p.runs) r.copyWithText(_inline(r.text)),
    ];

    final joined = <InlineRun>[];
    for (var r in runs) {
      final prev = joined.lastOrNull;
      if (prev != null) {
        if (_endsWithSpace(prev.text) && (r.text.startsWith(' ') || r.text.startsWith('\n'))) {
          r = r.copyWithText(r.text.trimLeft());
        }
        if (prev.text.endsWith(' ') && _closingPunct.hasMatch(r.text)) {
          joined[joined.length - 1] = prev.copyWithText(prev.text.trimRight());
        }
      }
      if (r.text.isNotEmpty) joined.add(r);
    }

    runs = <InlineRun>[];
    for (final r in joined) {
      final last = runs.lastOrNull;
      if (last != null && last.bold == r.bold && last.italic == r.italic) {
        runs[runs.length - 1] = last.copyWithText(last.text + r.text);
      } else {
        runs.add(r);
      }
    }

    while (runs.isNotEmpty && runs.first.text.trim().isEmpty) {
      runs.removeAt(0);
    }
    while (runs.isNotEmpty && runs.last.text.trim().isEmpty) {
      runs.removeLast();
    }
    if (runs.isEmpty) return null;
    runs[0] = runs[0].copyWithText(runs[0].text.trimLeft().replaceFirst(_dialogueDash, '— '));
    runs[runs.length - 1] = runs.last.copyWithText(runs.last.text.trimRight());

    final result = ParagraphBlock(runs, style: p.style);
    if (_pageNumber.hasMatch(result.plainText)) return null;
    return result;
  }

  static String _inline(String s) {
    if (s.isEmpty) return s;
    return s
        .replaceAll(_invisible, '')
        .replaceAll(_control, '')
        .replaceAll(_oddSpace, ' ')
        .replaceAll(_spaceRun, ' ')
        .replaceAll(_spacesAroundBreak, '\n')
        .replaceAll(_blankLines, '\n')
        .replaceAllMapped(_hyphenBreak, (m) => '${m[1]}${m[2]}')
        .replaceAllMapped(_spaceBeforePunct, (m) => m[1]!)
        .replaceAllMapped(_spaceAfterOpen, (m) => m[1]!)
        .replaceAllMapped(_missingSpaceAfterComma, (m) => '${m[1]} ')
        .replaceAll(_repeatedComma, ',')
        .replaceAll(_spacedHyphen, ' — ')
        .replaceAll(_doubleHyphen, '—');
  }

  static bool _endsWithSpace(String s) => s.endsWith(' ') || s.endsWith('\n');

  static bool _same(String a, String b) {
    final x = a.toLowerCase().replaceAll(_nonWord, '');
    return x.isNotEmpty && x == b.toLowerCase().replaceAll(_nonWord, '');
  }

  static String _nonEmpty(String a, String fallback) => a.isEmpty ? fallback.trim() : a;

  static final _invisible = RegExp('[\u00AD\u200B\u2060\uFEFF]');
  static final _control = RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]');
  static final _oddSpace = RegExp('[\t\r\u2000-\u200A\u202F\u205F\u3000]');
  static final _spaceRun = RegExp('[ \u00A0]{2,}');
  static final _multiSpace = RegExp(' {2,}');
  static final _spacesAroundBreak = RegExp('[ \u00A0]*\n[ \u00A0]*');
  static final _blankLines = RegExp('\n{2,}');
  static final _hyphenBreak = RegExp(
    r'(\p{Ll})- (?!(?:и|или|а|либо|та|чи|and|or|nor|to)[ ,.])(\p{Ll})',
    unicode: true,
  );
  static final _spaceBeforePunct = RegExp(r'(?<=[\p{L}\d»”"\)])[ \u00A0]+([,.;:!?…)\]»])', unicode: true);
  static final _spaceAfterOpen = RegExp(r'([(\[«„])[ \u00A0]+');
  static final _missingSpaceAfterComma = RegExp(r'(?<=\p{L})([,;])(?=\p{L})', unicode: true);
  static final _repeatedComma = RegExp(r',{2,}');
  static final _spacedHyphen = RegExp(r'(?<=\S) +-{1,2} +(?=\S)');
  static final _doubleHyphen = RegExp(r'(?<=\p{L})--(?=\p{L})', unicode: true);
  static final _dialogueDash = RegExp(r'^(?:-{1,2}|–) ');
  static final _closingPunct = RegExp(r'^[,.;:!?…)\]»]');
  static final _pageNumber = RegExp(r'^[-–—]\s*\d{1,4}\s*[-–—]$');
  static final _nonWord = RegExp(r'[^\p{L}\d]', unicode: true);
}
