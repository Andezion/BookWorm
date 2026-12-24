import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../domain/services/statistics.dart';

enum LibraryView { grid, list, shelf }

enum LibrarySort {
  added('Date added'),
  recent('Recently read'),
  title('Title'),
  author('Author'),
  year('Publication year'),
  progress('Progress');

  const LibrarySort(this.label);

  final String label;
}

class LibraryFilter {
  const LibraryFilter({
    this.query = '',
    this.status,
    this.format,
    this.language,
    this.genre,
    this.series,
    this.author,
    this.collectionId,
    this.favoritesOnly = false,
    this.sort = LibrarySort.added,
    this.view = LibraryView.grid,
  });

  final String query;
  final ReadingStatus? status;
  final String? format;
  final String? language;
  final String? genre;
  final String? series;
  final String? author;
  final int? collectionId;
  final bool favoritesOnly;
  final LibrarySort sort;
  final LibraryView view;

  int get activeCount => [
    status,
    format,
    language,
    genre,
    series,
    author,
    collectionId,
    if (favoritesOnly) true,
  ].nonNulls.length;

  LibraryFilter copyWith({
    String? query,
    ReadingStatus? Function()? status,
    String? Function()? format,
    String? Function()? language,
    String? Function()? genre,
    String? Function()? series,
    String? Function()? author,
    int? Function()? collectionId,
    bool? favoritesOnly,
    LibrarySort? sort,
    LibraryView? view,
  }) => LibraryFilter(
    query: query ?? this.query,
    status: status != null ? status() : this.status,
    format: format != null ? format() : this.format,
    language: language != null ? language() : this.language,
    genre: genre != null ? genre() : this.genre,
    series: series != null ? series() : this.series,
    author: author != null ? author() : this.author,
    collectionId: collectionId != null ? collectionId() : this.collectionId,
    favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    sort: sort ?? this.sort,
    view: view ?? this.view,
  );

  LibraryFilter cleared() => LibraryFilter(query: query, sort: sort, view: view);

  List<Book> apply(List<Book> books, List<CollectionEntry> entries) {
    final q = query.trim().toLowerCase();
    final inCollection = collectionId == null
        ? null
        : entries.where((e) => e.collectionId == collectionId).map((e) => e.bookId).toSet();
    final filtered = books.where((b) {
      if (q.isNotEmpty &&
          !('${b.title} ${b.author} ${b.seriesName ?? ''} ${b.genres}'.toLowerCase().contains(q))) {
        return false;
      }
      if (status != null && b.status != status) return false;
      if (format != null && b.format != format) return false;
      if (language != null && b.language != language) return false;
      if (genre != null && !splitGenres(b.genres).contains(genre)) return false;
      if (series != null && b.seriesName != series) return false;
      if (author != null && !splitAuthors(b.author).contains(author)) return false;
      if (favoritesOnly && !b.favorite) return false;
      if (inCollection != null && !inCollection.contains(b.id)) return false;
      return true;
    }).toList();

    int cmp(Book a, Book b) => switch (sort) {
      LibrarySort.added => b.addedAt.compareTo(a.addedAt),
      LibrarySort.recent => (b.lastOpenedAt ?? b.addedAt).compareTo(a.lastOpenedAt ?? a.addedAt),
      LibrarySort.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      LibrarySort.author => a.author.toLowerCase().compareTo(b.author.toLowerCase()),
      LibrarySort.year => (a.year ?? 99999).compareTo(b.year ?? 99999),
      LibrarySort.progress => b.progress.compareTo(a.progress),
    };
    return filtered.sorted(cmp);
  }
}

class LibraryFilterNotifier extends Notifier<LibraryFilter> {
  @override
  LibraryFilter build() => const LibraryFilter();

  void update(LibraryFilter Function(LibraryFilter) change) => state = change(state);
}

final libraryFilterProvider = NotifierProvider<LibraryFilterNotifier, LibraryFilter>(LibraryFilterNotifier.new);

final editionsByWorkProvider = Provider<Map<String, List<Book>>>((ref) {
  final books = ref.watch(booksProvider).value ?? const <Book>[];
  return groupBy(books, workOf);
});

List<Book> onePerWork(List<Book> sorted) {
  final byWork = groupBy(sorted, workOf);
  final seen = <String>{};
  return [
    for (final b in sorted)
      if (seen.add(workOf(b)))
        byWork[workOf(b)]!.length == 1
            ? b
            : byWork[workOf(b)]!.sorted((x, y) => (y.lastOpenedAt ?? DateTime(0)).compareTo(x.lastOpenedAt ?? DateTime(0))).first,
  ];
}

final filteredBooksProvider = Provider<List<Book>>((ref) {
  final books = ref.watch(booksProvider).value ?? const [];
  final entries = ref.watch(collectionEntriesProvider).value ?? const [];
  return onePerWork(ref.watch(libraryFilterProvider).apply(books, entries));
});
