import 'package:material_ui/material_ui.dart';

import '../../domain/models/book_document.dart';
import 'block_style.dart';

class PageSlice {
  PageSlice(this.blocks, this.startOffset);

  final List<DocBlock> blocks;

  final int startOffset;

  bool get isImagePage => blocks.length == 1 && blocks.first is ImageBlock;
}

List<PageSlice> paginateChapter(DocChapter chapter, Size size, ReaderStyle style) {
  final pages = <PageSlice>[];
  final width = size.width;
  final maxHeight = size.height - style.settings.fontSize * 0.4;

  var current = <DocBlock>[];
  var currentStart = 0;
  var used = 0.0;

  void flush(int nextStart) {
    if (current.isNotEmpty) pages.add(PageSlice(current, currentStart));
    current = [];
    used = 0;
    currentStart = nextStart;
  }

  var offset = 0;
  for (final block in chapter.blocks.expand(_chunk)) {
    if (block is ImageBlock) {
      flush(offset);
      pages.add(PageSlice([block], offset));
      offset += block.weight;
      currentStart = offset;
      continue;
    }

    DocBlock piece = block;
    var pieceOffset = offset;
    while (true) {
      final pad = style.paddingFor(piece);
      final tp = style.painterFor(piece, width);
      final h = tp.height + pad.vertical;
      final remaining = maxHeight - used;

      if (h <= remaining) {
        if (current.isEmpty) currentStart = pieceOffset;
        current.add(piece);
        used += h;
        tp.dispose();
        break;
      }

      if (piece is ParagraphBlock) {
        final split = _fitLines(tp, remaining - pad.vertical);
        tp.dispose();
        if (split > 0 && split < piece.plainText.length) {
          final (head, tail) = piece.splitAt(split);
          if (current.isEmpty) currentStart = pieceOffset;
          current.add(head);
          flush(pieceOffset + split);
          final trimmed = _trimStart(tail);
          pieceOffset += split + (tail.plainText.length - trimmed.plainText.length);
          piece = trimmed;
          continue;
        }
      } else {
        tp.dispose();
      }

      if (current.isEmpty) {
        currentStart = pieceOffset;
        current.add(piece);
        flush(pieceOffset + piece.weight);
        break;
      }
      flush(pieceOffset);
    }
    offset += block.weight;
  }
  flush(offset);
  if (pages.isEmpty) pages.add(PageSlice(const [], 0));
  return pages;
}

const _maxChunk = 2000;

Iterable<DocBlock> _chunk(DocBlock block) sync* {
  if (block is! ParagraphBlock || block.weight <= _maxChunk * 2) {
    yield block;
    return;
  }
  var rest = block;
  while (rest.weight > _maxChunk * 2) {
    final text = rest.plainText;
    var cut = text.indexOf(' ', _maxChunk);
    if (cut < 0 || cut > _maxChunk * 2) cut = _maxChunk;
    final (head, tail) = rest.splitAt(cut + 1);
    yield head;
    rest = tail;
  }
  yield rest;
}

int _fitLines(TextPainter tp, double height) {
  if (height <= 0) return 0;
  final lines = tp.computeLineMetrics();
  var y = 0.0;
  var fit = 0;
  for (final line in lines) {
    if (y + line.height > height) break;
    y += line.height;
    fit++;
  }
  if (fit == 0) return 0;
  final last = lines[fit - 1];
  final pos = tp.getPositionForOffset(Offset(tp.width - 1, last.baseline - last.ascent / 2));
  return tp.getLineBoundary(pos).end;
}

ParagraphBlock _trimStart(ParagraphBlock p) {
  if (p.runs.isEmpty) return p;
  final first = p.runs.first;
  final trimmed = first.text.trimLeft();
  if (trimmed.length == first.text.length) return p;
  return ParagraphBlock([first.copyWithText(trimmed), ...p.runs.skip(1)], style: p.style);
}

int pageForOffset(List<PageSlice> pages, int charOffset) {
  for (var i = pages.length - 1; i >= 0; i--) {
    if (pages[i].startOffset <= charOffset) return i;
  }
  return 0;
}
