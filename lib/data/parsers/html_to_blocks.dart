import 'package:html/dom.dart' as dom;

import '../../domain/models/book_document.dart';
import 'text_decoding.dart';

class HtmlToBlocks {
  HtmlToBlocks({this.resolveImage});

  final String? Function(String src)? resolveImage;

  final List<DocBlock> _blocks = [];
  final List<InlineRun> _runs = [];
  ParagraphStyle _style = ParagraphStyle.normal;

  static const _blockTags = {
    'p', 'div', 'section', 'article', 'header', 'footer', 'aside', 'main', //
    'body', 'li', 'ul', 'ol', 'dl', 'dt', 'dd', 'table', 'tr', 'td', 'th',
    'tbody', 'thead', 'figure', 'figcaption', 'nav', 'pre', 'center',
  };
  static const _skipTags = {'script', 'style', 'head', 'title', 'meta', 'link', 'noscript'};

  List<DocBlock> convert(dom.Node root) {
    _walk(root, bold: false, italic: false);
    _flush();
    return List.of(_blocks);
  }

  void _walk(dom.Node node, {required bool bold, required bool italic}) {
    if (node is dom.Text) {
      final text = collapseWhitespace(node.text);
      if (text.isNotEmpty) _runs.add(InlineRun(text, bold: bold, italic: italic));
      return;
    }
    if (node is! dom.Element) {
      for (final child in node.nodes) {
        _walk(child, bold: bold, italic: italic);
      }
      return;
    }

    final tag = node.localName?.toLowerCase() ?? '';
    if (_skipTags.contains(tag)) return;

    final heading = RegExp(r'^h([1-6])$').firstMatch(tag);
    if (heading != null) {
      _flush();
      final text = collapseWhitespace(node.text).trim();
      if (text.isNotEmpty) _blocks.add(HeadingBlock(text, level: int.parse(heading.group(1)!)));
      return;
    }

    switch (tag) {
      case 'br':
        _runs.add(const InlineRun('\n'));
        return;
      case 'hr':
        _flush();
        _blocks.add(const SeparatorBlock());
        return;
      case 'img' || 'image':
        final src =
            node.attributes['src'] ??
            node.attributes['xlink:href'] ??
            node.attributes['href'] ??
            node.attributes.entries.where((e) => '${e.key}'.endsWith('href')).firstOrNull?.value;
        final id = src == null ? null : resolveImage?.call(src);
        if (id != null) {
          _flush();
          _blocks.add(ImageBlock(id, alt: node.attributes['alt']));
        }
        return;
      case 'blockquote':
        _flush();
        final prev = _style;
        _style = ParagraphStyle.quote;
        _children(node, bold: bold, italic: italic);
        _flush();
        _style = prev;
        return;
      case 'li':
        _flush();
        _runs.add(const InlineRun('•  '));
        _children(node, bold: bold, italic: italic);
        _flush();
        return;
      case 'sup' || 'sub':
        final text = collapseWhitespace(node.text).trim();
        if (text.isNotEmpty) _runs.add(InlineRun('[$text]', bold: bold, italic: italic));
        return;
    }

    final isBold = bold || tag == 'b' || tag == 'strong' || tag == 'th';
    final isItalic = italic || tag == 'i' || tag == 'em' || tag == 'cite';

    if (_blockTags.contains(tag)) {
      _flush();
      final prev = _style;
      if (tag == 'center' || (node.attributes['class'] ?? '').contains('center')) {
        _style = ParagraphStyle.center;
      }
      _children(node, bold: isBold, italic: isItalic);
      _flush();
      _style = prev;
    } else {
      _children(node, bold: isBold, italic: isItalic);
    }
  }

  void _children(dom.Element node, {required bool bold, required bool italic}) {
    for (final child in node.nodes) {
      _walk(child, bold: bold, italic: italic);
    }
  }

  void _flush() {
    if (_runs.isEmpty) return;
    final runs = _normalise(_runs);
    _runs.clear();
    if (runs.isNotEmpty) _blocks.add(ParagraphBlock(runs, style: _style));
  }

  static List<InlineRun> _normalise(List<InlineRun> input) {
    final merged = <InlineRun>[];
    for (final r in input) {
      final last = merged.lastOrNull;
      if (last != null && last.bold == r.bold && last.italic == r.italic) {
        merged[merged.length - 1] = last.copyWithText(last.text + r.text);
      } else {
        merged.add(r);
      }
    }
    while (merged.isNotEmpty && merged.first.text.trimLeft().isEmpty) {
      merged.removeAt(0);
    }
    while (merged.isNotEmpty && merged.last.text.trimRight().isEmpty) {
      merged.removeLast();
    }
    if (merged.isEmpty) return merged;
    merged[0] = merged[0].copyWithText(merged[0].text.trimLeft());
    merged[merged.length - 1] = merged.last.copyWithText(merged.last.text.trimRight());
    return [
      for (final r in merged) r.copyWithText(r.text.replaceAll(RegExp(r' *\n *'), '\n')),
    ];
  }
}
