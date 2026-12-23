import 'dart:typed_data';

class BookDocument {
  BookDocument({required this.chapters, Map<String, Uint8List>? resources})
    : resources = resources ?? {};

  final List<DocChapter> chapters;

  final Map<String, Uint8List> resources;

  static const version = 3;

  int get totalChars => chapters.fold(0, (sum, c) => sum + c.charCount);

  Map<String, Object?> toJson() => {
    'v': version,
    'chapters': [for (final c in chapters) c.toJson()],
  };

  factory BookDocument.fromJson(Map<String, Object?> json) => BookDocument(
    chapters: [
      for (final c in json['chapters']! as List) DocChapter.fromJson(c as Map<String, Object?>),
    ],
  );
}

class DocChapter {
  DocChapter({required this.title, required this.blocks});

  final String title;
  final List<DocBlock> blocks;

  late final int charCount = blocks.fold(0, (sum, b) => sum + b.weight);

  Map<String, Object?> toJson() => {
    't': title,
    'b': [for (final b in blocks) b.toJson()],
  };

  factory DocChapter.fromJson(Map<String, Object?> json) => DocChapter(
    title: json['t']! as String,
    blocks: [for (final b in json['b']! as List) DocBlock.fromJson(b as Map<String, Object?>)],
  );
}

class InlineRun {
  const InlineRun(this.text, {this.bold = false, this.italic = false});

  final String text;
  final bool bold;
  final bool italic;

  InlineRun copyWithText(String t) => InlineRun(t, bold: bold, italic: italic);

  Object toJson() => (bold || italic) ? [text, (bold ? 1 : 0) | (italic ? 2 : 0)] : text;

  factory InlineRun.fromJson(Object json) {
    if (json is String) return InlineRun(json);
    final list = json as List;
    final flags = list[1] as int;
    return InlineRun(list[0] as String, bold: flags & 1 != 0, italic: flags & 2 != 0);
  }
}

enum ParagraphStyle { normal, quote, poem, center, note }

sealed class DocBlock {
  const DocBlock();

  int get weight;

  Map<String, Object?> toJson();

  factory DocBlock.fromJson(Map<String, Object?> json) => switch (json['k']) {
    'h' => HeadingBlock(json['x']! as String, level: json['l']! as int),
    'p' => ParagraphBlock(
      [for (final r in json['r']! as List) InlineRun.fromJson(r as Object)],
      style: ParagraphStyle.values[(json['s'] as int?) ?? 0],
    ),
    'i' => ImageBlock(json['id']! as String, alt: json['a'] as String?),
    _ => const SeparatorBlock(),
  };
}

class HeadingBlock extends DocBlock {
  const HeadingBlock(this.text, {this.level = 1});

  final String text;
  final int level;

  @override
  int get weight => text.length;

  @override
  Map<String, Object?> toJson() => {'k': 'h', 'x': text, 'l': level};
}

class ParagraphBlock extends DocBlock {
  ParagraphBlock(this.runs, {this.style = ParagraphStyle.normal});

  ParagraphBlock.text(String text, {ParagraphStyle style = ParagraphStyle.normal})
    : this([InlineRun(text)], style: style);

  final List<InlineRun> runs;
  final ParagraphStyle style;

  late final String plainText = runs.map((r) => r.text).join();

  @override
  int get weight => plainText.length;

  (ParagraphBlock, ParagraphBlock) splitAt(int offset) {
    final head = <InlineRun>[];
    final tail = <InlineRun>[];
    var pos = 0;
    for (final run in runs) {
      final end = pos + run.text.length;
      if (end <= offset) {
        head.add(run);
      } else if (pos >= offset) {
        tail.add(run);
      } else {
        head.add(run.copyWithText(run.text.substring(0, offset - pos)));
        tail.add(run.copyWithText(run.text.substring(offset - pos)));
      }
      pos = end;
    }
    return (ParagraphBlock(head, style: style), ParagraphBlock(tail, style: style));
  }

  @override
  Map<String, Object?> toJson() => {
    'k': 'p',
    'r': [for (final r in runs) r.toJson()],
    if (style != ParagraphStyle.normal) 's': style.index,
  };
}

class ImageBlock extends DocBlock {
  const ImageBlock(this.resourceId, {this.alt});

  final String resourceId;
  final String? alt;

  @override
  int get weight => 200;

  @override
  Map<String, Object?> toJson() => {'k': 'i', 'id': resourceId, if (alt != null) 'a': alt};
}

class SeparatorBlock extends DocBlock {
  const SeparatorBlock();

  @override
  int get weight => 1;

  @override
  Map<String, Object?> toJson() => {'k': 's'};
}
