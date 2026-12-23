import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../../domain/models/book_document.dart';
import '../../domain/models/book_metadata.dart';
import 'format_handler.dart';
import 'html_to_blocks.dart';
import 'text_decoding.dart';

class EpubHandler implements BookFormatHandler {
  @override
  BookFormat get format => BookFormat.epub;

  @override
  Future<BookMetadata> readMetadata(String filePath) async =>
      _withPackage(filePath, (pkg) => pkg.metadata());

  @override
  Future<BookDocument> parse(String filePath) async => _withPackage(filePath, (pkg) => pkg.document());

  Future<T> _withPackage<T>(String filePath, T Function(_EpubPackage pkg) body) async {
    final input = InputFileStream(filePath);
    try {
      final archive = ZipDecoder().decodeStream(input);
      return body(_EpubPackage.open(archive));
    } finally {
      await input.close();
    }
  }
}

class _ManifestItem {
  _ManifestItem(this.id, this.href, this.mediaType, this.properties);
  final String id;
  final String href;
  final String mediaType;
  final String properties;
}

class _EpubPackage {
  _EpubPackage(this.archive, this.opfPath, this.opf);

  final Archive archive;
  final String opfPath;
  final XmlDocument opf;

  late final String _base = p.posix.dirname(opfPath);

  late final Map<String, _ManifestItem> manifest = {
    for (final item in _elements(opf, 'item'))
      if (item.getAttribute('id') != null && item.getAttribute('href') != null)
        item.getAttribute('id')!: _ManifestItem(
          item.getAttribute('id')!,
          _resolve(_base, item.getAttribute('href')!),
          item.getAttribute('media-type') ?? '',
          item.getAttribute('properties') ?? '',
        ),
  };

  static _EpubPackage open(Archive archive) {
    final container = _readText(archive, 'META-INF/container.xml');
    String? opfPath;
    if (container != null) {
      final doc = XmlDocument.parse(container);
      opfPath = _elements(doc, 'rootfile').firstOrNull?.getAttribute('full-path');
    }
    opfPath ??= archive.files.where((f) => f.name.toLowerCase().endsWith('.opf')).firstOrNull?.name;
    if (opfPath == null) throw UnsupportedFormatException('Broken EPUB: no package document');
    final opfText = _readText(archive, opfPath);
    if (opfText == null) throw UnsupportedFormatException('Broken EPUB: missing $opfPath');
    return _EpubPackage(archive, opfPath, XmlDocument.parse(opfText));
  }

  String? _meta(String localName) {
    final el = _elements(opf, localName).where((e) => e.innerText.trim().isNotEmpty).firstOrNull;
    return el?.innerText.trim();
  }

  BookMetadata metadata() {
    final metas = _elements(opf, 'meta').toList();
    String? metaNamed(String name) =>
        metas.where((m) => m.getAttribute('name') == name).firstOrNull?.getAttribute('content');

    var seriesName = metaNamed('calibre:series');
    var seriesIndex = double.tryParse(metaNamed('calibre:series_index') ?? '');
    if (seriesName == null) {
      final collection = metas.where((m) => m.getAttribute('property') == 'belongs-to-collection').firstOrNull;
      if (collection != null) {
        seriesName = collection.innerText.trim();
        final id = collection.getAttribute('id');
        final pos = metas
            .where((m) => m.getAttribute('property') == 'group-position' && m.getAttribute('refines') == '#$id')
            .firstOrNull;
        seriesIndex = double.tryParse(pos?.innerText.trim() ?? '');
      }
    }

    final authors = _elements(opf, 'creator').map((e) => e.innerText.trim()).where((s) => s.isNotEmpty);
    final description = _meta('description');

    return BookMetadata(
      title: _meta('title') ?? 'Untitled',
      author: authors.join(', '),
      description: description == null ? null : _stripHtml(description),
      year: parseYear(_meta('date')),
      language: _meta('language'),
      genres: _elements(opf, 'subject').map((e) => e.innerText.trim()).where((s) => s.isNotEmpty).toList(),
      seriesName: (seriesName?.isEmpty ?? true) ? null : seriesName,
      seriesIndex: seriesIndex,
      cover: _cover(metaNamed('cover')),
    );
  }

  Uint8List? _cover(String? coverId) {
    final item =
        manifest.values.where((i) => i.properties.contains('cover-image')).firstOrNull ??
        (coverId == null ? null : manifest[coverId]) ??
        manifest.values
            .where((i) => i.mediaType.startsWith('image/') && i.href.toLowerCase().contains('cover'))
            .firstOrNull;
    return item == null ? null : _readBytes(archive, item.href);
  }

  BookDocument document() {
    final toc = _tableOfContents();
    final resources = <String, Uint8List>{};
    final chapters = <DocChapter>[];

    final spine = _elements(opf, 'itemref')
        .where((e) => e.getAttribute('linear') != 'no')
        .map((e) => manifest[e.getAttribute('idref')])
        .nonNulls;

    for (final item in spine) {
      final bytes = _readBytes(archive, item.href);
      if (bytes == null) continue;
      final dom = html_parser.parse(decodeText(bytes, declaredEncoding: xmlDeclaredEncoding(bytes)));
      final converter = HtmlToBlocks(
        resolveImage: (src) {
          final path = _resolve(p.posix.dirname(item.href), src);
          if (resources.containsKey(path)) return path;
          final data = _readBytes(archive, path);
          if (data == null) return null;
          resources[path] = data;
          return path;
        },
      );
      final blocks = converter.convert(dom.body ?? dom.documentElement!);
      if (blocks.isEmpty) continue;
      final firstHeading = blocks.whereType<HeadingBlock>().firstOrNull?.text;
      final title = toc[item.href] ?? firstHeading ?? 'Chapter ${chapters.length + 1}';
      chapters.add(DocChapter(title: title, blocks: blocks));
    }
    if (chapters.isEmpty) throw UnsupportedFormatException('This EPUB has no readable content');
    return BookDocument(chapters: chapters, resources: resources);
  }

  Map<String, String> _tableOfContents() {
    final result = <String, String>{};
    void add(String base, String? href, String title) {
      if (href == null || title.trim().isEmpty) return;
      result.putIfAbsent(_resolve(base, href), () => collapseWhitespace(title).trim());
    }

    final nav = manifest.values.where((i) => i.properties.split(' ').contains('nav')).firstOrNull;
    if (nav != null) {
      final text = _readText(archive, nav.href);
      if (text != null) {
        final dom = html_parser.parse(text);
        for (final a in dom.querySelectorAll('nav a')) {
          add(p.posix.dirname(nav.href), a.attributes['href'], a.text);
        }
      }
    }
    if (result.isEmpty) {
      final ncxId = _elements(opf, 'spine').firstOrNull?.getAttribute('toc');
      final ncx =
          manifest[ncxId] ?? manifest.values.where((i) => i.mediaType == 'application/x-dtbncx+xml').firstOrNull;
      final text = ncx == null ? null : _readText(archive, ncx.href);
      if (text != null) {
        final doc = XmlDocument.parse(text);
        for (final point in _elements(doc, 'navPoint')) {
          final label = _elements(point, 'text').firstOrNull?.innerText ?? '';
          final src = _elements(point, 'content').firstOrNull?.getAttribute('src');
          add(p.posix.dirname(ncx!.href), src, label);
        }
      }
    }
    return result;
  }

  static String _stripHtml(String s) =>
      collapseWhitespace(html_parser.parseFragment(s).text ?? s).trim();
}

Iterable<XmlElement> _elements(XmlNode node, String localName) =>
    node.descendants.whereType<XmlElement>().where((e) => e.name.local == localName);

String _resolve(String base, String href) {
  var clean = href.split('#').first;
  try {
    clean = Uri.decodeComponent(clean);
  } on ArgumentError {
    // keep as is
  }
  final joined = base.isEmpty || base == '.' ? clean : p.posix.join(base, clean);
  return p.posix.normalize(joined);
}

ArchiveFile? _find(Archive archive, String path) =>
    archive.findFile(path) ??
    archive.files.where((f) => f.name.toLowerCase() == path.toLowerCase()).firstOrNull;

Uint8List? _readBytes(Archive archive, String path) => _find(archive, path)?.readBytes();

String? _readText(Archive archive, String path) {
  final bytes = _readBytes(archive, path);
  return bytes == null ? null : utf8.decode(bytes, allowMalformed: true);
}
