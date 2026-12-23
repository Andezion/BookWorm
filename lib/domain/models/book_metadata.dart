import 'dart:typed_data';

enum BookFormat {
  epub('EPUB', reflowable: true),
  fb2('FB2', reflowable: true),
  txt('TXT', reflowable: true),
  html('HTML', reflowable: true),
  cbz('CBZ', reflowable: true),
  pdf('PDF', reflowable: false);

  const BookFormat(this.label, {required this.reflowable});

  final String label;

  final bool reflowable;

  static BookFormat? tryParse(String name) => values.where((f) => f.name == name).firstOrNull;
}

class BookMetadata {
  const BookMetadata({
    required this.title,
    this.author = '',
    this.description,
    this.year,
    this.genres = const [],
    this.language,
    this.seriesName,
    this.seriesIndex,
    this.cover,
    this.pageCount,
  });

  final String title;
  final String author;
  final String? description;
  final int? year;
  final List<String> genres;
  final String? language;
  final String? seriesName;
  final double? seriesIndex;
  final Uint8List? cover;

  final int? pageCount;
}

const charsPerPage = 1800;

int estimatePages(int chars) => chars <= 0 ? 1 : (chars / charsPerPage).ceil();

int? parseYear(String? value) {
  if (value == null) return null;
  final m = RegExp(r'(1[0-9]{3}|20[0-9]{2})').firstMatch(value);
  return m == null ? null : int.parse(m.group(0)!);
}
