import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../domain/models/book_document.dart';
import '../../domain/models/book_metadata.dart';
import 'format_handler.dart';
import 'text_decoding.dart';

class Fb2Handler implements BookFormatHandler {
  @override
  BookFormat get format => BookFormat.fb2;

  @override
  Future<BookMetadata> readMetadata(String filePath) async =>
      Fb2Parser(await _load(filePath)).metadata();

  @override
  Future<BookDocument> parse(String filePath) async => Fb2Parser(await _load(filePath)).document();

  static Future<XmlDocument> _load(String path) async {
    var bytes = await File(path).readAsBytes();
    if (bytes.length > 2 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
      final archive = ZipDecoder().decodeBytes(bytes);
      final entry = archive.files.where((f) => f.isFile && f.name.toLowerCase().endsWith('.fb2')).firstOrNull;
      if (entry == null) throw UnsupportedFormatException('ZIP archive contains no .fb2 file');
      bytes = entry.readBytes()!;
    }
    return parseFb2Bytes(bytes);
  }
}

XmlDocument parseFb2Bytes(Uint8List bytes) =>
    XmlDocument.parse(decodeText(bytes, declaredEncoding: xmlDeclaredEncoding(bytes)));

class Fb2Parser {
  Fb2Parser(this.doc);

  final XmlDocument doc;

  XmlElement? get _titleInfo => _first(doc, 'title-info');

  BookMetadata metadata() {
    final info = _titleInfo;
    final authors = info == null
        ? <String>[]
        : _children(info, 'author')
              .map(
                (a) => ['first-name', 'middle-name', 'last-name']
                    .map((n) => _first(a, n)?.innerText.trim() ?? '')
                    .where((s) => s.isNotEmpty)
                    .join(' '),
              )
              .where((s) => s.isNotEmpty)
              .toList();
    final sequence = info == null ? null : _children(info, 'sequence').firstOrNull;
    final annotation = info == null ? null : _first(info, 'annotation');

    return BookMetadata(
      title: _text(info, 'book-title') ?? 'Untitled',
      author: authors.join(', '),
      description: annotation == null ? null : collapseWhitespace(annotation.innerText).trim(),
      year: parseYear(_text(info, 'date') ?? _text(_first(doc, 'publish-info'), 'year')),
      language: _text(info, 'lang'),
      genres: info == null
          ? []
          : _children(info, 'genre').map((g) => fb2GenreName(g.innerText.trim())).toSet().toList(),
      seriesName: sequence?.getAttribute('name'),
      seriesIndex: double.tryParse(sequence?.getAttribute('number') ?? ''),
      cover: _coverBytes(),
    );
  }

  Uint8List? _coverBytes() {
    final coverpage = _titleInfo == null ? null : _first(_titleInfo!, 'coverpage');
    final image = coverpage == null ? null : _first(coverpage, 'image');
    final href = image == null ? null : _href(image);
    return href == null ? null : _binaries()[href];
  }

  Map<String, Uint8List>? _binaryCache;

  Map<String, Uint8List> _binaries() => _binaryCache ??= {
    for (final b in doc.rootElement.childElements.where((e) => e.name.local == 'binary'))
      if (b.getAttribute('id') != null)
        b.getAttribute('id')!: base64.decode(b.innerText.replaceAll(RegExp(r'\s'), '')),
  };

  BookDocument document() {
    final bodies = doc.rootElement.childElements.where((e) => e.name.local == 'body').toList();
    if (bodies.isEmpty) throw UnsupportedFormatException('FB2 file has no body');
    final main = bodies.firstWhere((b) => b.getAttribute('name') == null, orElse: () => bodies.first);
    final binaries = _binaries();
    final used = <String, Uint8List>{};
    final chapters = <DocChapter>[];

    String? useImage(XmlElement img) {
      final id = _href(img);
      if (id == null || !binaries.containsKey(id)) return null;
      used[id] = binaries[id]!;
      return id;
    }

    final sections = main.childElements.where((e) => e.name.local == 'section').toList();
    final intro = <DocBlock>[];
    for (final el in main.childElements.where((e) => e.name.local != 'section')) {
      _convert(el, intro, useImage, depth: 1);
    }
    if (intro.isNotEmpty) chapters.add(DocChapter(title: _firstHeading(intro) ?? 'Title', blocks: intro));

    for (final section in sections) {
      final blocks = <DocBlock>[];
      _convert(section, blocks, useImage, depth: 1);
      if (blocks.isEmpty) continue;
      chapters.add(DocChapter(title: _firstHeading(blocks) ?? 'Chapter ${chapters.length + 1}', blocks: blocks));
    }

    for (final notes in bodies.where((b) => b != main)) {
      final blocks = <DocBlock>[];
      _convert(notes, blocks, useImage, depth: 2);
      if (blocks.isNotEmpty) chapters.add(DocChapter(title: 'Notes', blocks: blocks));
    }
    if (chapters.isEmpty) throw UnsupportedFormatException('FB2 file has no readable content');
    return BookDocument(chapters: chapters, resources: used);
  }

  void _convert(
    XmlElement el,
    List<DocBlock> out,
    String? Function(XmlElement) useImage, {
    required int depth,
    ParagraphStyle style = ParagraphStyle.normal,
  }) {
    switch (el.name.local) {
      case 'section':
        for (final c in el.childElements) {
          _convert(c, out, useImage, depth: depth + 1, style: style);
        }
      case 'title':
        final text = el.childElements.map((e) => collapseWhitespace(e.innerText).trim()).where((s) => s.isNotEmpty);
        final joined = text.isEmpty ? collapseWhitespace(el.innerText).trim() : text.join('. ');
        if (joined.isNotEmpty) out.add(HeadingBlock(joined, level: depth.clamp(1, 6)));
      case 'subtitle':
        final t = collapseWhitespace(el.innerText).trim();
        if (t.isNotEmpty) out.add(HeadingBlock(t, level: (depth + 1).clamp(1, 6)));
      case 'p' || 'v' || 'text-author':
        final runs = _inline(el, bold: false, italic: el.name.local == 'text-author');
        if (runs.isNotEmpty) out.add(ParagraphBlock(runs, style: style));
      case 'empty-line':
        out.add(const SeparatorBlock());
      case 'image':
        final id = useImage(el);
        if (id != null) out.add(ImageBlock(id));
      case 'epigraph' || 'cite' || 'annotation':
        for (final c in el.childElements) {
          _convert(c, out, useImage, depth: depth, style: ParagraphStyle.quote);
        }
      case 'poem' || 'stanza':
        for (final c in el.childElements) {
          _convert(c, out, useImage, depth: depth, style: ParagraphStyle.poem);
        }
        if (el.name.local == 'stanza') out.add(const SeparatorBlock());
      case 'table':
        for (final row in el.childElements) {
          final t = row.childElements.map((c) => collapseWhitespace(c.innerText).trim()).join('  |  ');
          if (t.isNotEmpty) out.add(ParagraphBlock.text(t));
        }
      case 'body':
        for (final c in el.childElements) {
          _convert(c, out, useImage, depth: depth, style: style);
        }
      default:
        final t = collapseWhitespace(el.innerText).trim();
        if (t.isNotEmpty) out.add(ParagraphBlock.text(t, style: style));
    }
  }

  List<InlineRun> _inline(XmlElement el, {required bool bold, required bool italic}) {
    final runs = <InlineRun>[];
    void walk(XmlNode node, bool b, bool i) {
      if (node is XmlText || node is XmlCDATA) {
        final t = collapseWhitespace(node.value ?? '');
        if (t.isNotEmpty) runs.add(InlineRun(t, bold: b, italic: i));
      } else if (node is XmlElement) {
        final n = node.name.local;
        if (n == 'a' && node.getAttribute('type') == 'note') {
          runs.add(InlineRun('[${node.innerText.trim()}]', bold: b, italic: i));
          return;
        }
        for (final c in node.children) {
          walk(c, b || n == 'strong', i || n == 'emphasis');
        }
      }
    }

    walk(el, bold, italic);
    if (runs.isEmpty) return runs;
    runs[0] = runs[0].copyWithText(runs[0].text.trimLeft());
    runs[runs.length - 1] = runs.last.copyWithText(runs.last.text.trimRight());
    return runs.where((r) => r.text.isNotEmpty).toList();
  }

  static String? _firstHeading(List<DocBlock> blocks) => blocks.whereType<HeadingBlock>().firstOrNull?.text;

  static String? _href(XmlElement el) {
    final attr = el.attributes.where((a) => a.name.local == 'href').firstOrNull?.value;
    return attr?.replaceFirst('#', '');
  }

  static XmlElement? _first(XmlNode? node, String local) =>
      node?.descendants.whereType<XmlElement>().where((e) => e.name.local == local).firstOrNull;

  static Iterable<XmlElement> _children(XmlElement node, String local) =>
      node.childElements.where((e) => e.name.local == local);

  static String? _text(XmlNode? node, String local) {
    final t = _first(node, local)?.innerText.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}

String fb2GenreName(String code) =>
    const {
      'sf': 'Science Fiction',
      'sf_fantasy': 'Fantasy',
      'sf_history': 'Alternative History',
      'sf_action': 'Science Fiction',
      'sf_epic': 'Epic Fantasy',
      'sf_heroic': 'Heroic Fantasy',
      'sf_detective': 'Detective',
      'sf_cyberpunk': 'Cyberpunk',
      'sf_space': 'Space Opera',
      'sf_social': 'Social Science Fiction',
      'sf_horror': 'Horror',
      'sf_humor': 'Humorous Fantasy',
      'sf_postapocalyptic': 'Post-apocalyptic',
      'child_tale': 'Fairy Tale',
      'child_prose': 'Children',
      'child_sf': 'Children',
      'det_classic': 'Detective',
      'detective': 'Detective',
      'det_irony': 'Detective',
      'thriller': 'Thriller',
      'prose_classic': 'Classic',
      'prose_contemporary': 'Contemporary Prose',
      'prose_history': 'Historical Fiction',
      'prose_rus_classic': 'Classic',
      'love_contemporary': 'Romance',
      'love': 'Romance',
      'adventure': 'Adventure',
      'adv_history': 'Historical Adventure',
      'poetry': 'Poetry',
      'humor': 'Humor',
      'nonf_biography': 'Biography',
      'sci_philosophy': 'Philosophy',
      'sci_history': 'History',
      'sci_psychology': 'Psychology',
      'comp_programming': 'Programming',
    }[code] ??
    code;
