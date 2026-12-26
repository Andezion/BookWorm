import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../domain/models/book_metadata.dart';
import '../../domain/services/statistics.dart';
import '../../shared/widgets.dart';
import '../../themes/engine/theme_package.dart';
import '../../themes/engine/themed_background.dart';
import 'book_actions.dart';
import 'library_filter.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  bool _searching = false;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(appThemeProvider);
    final filter = ref.watch(libraryFilterProvider);
    final notifier = ref.read(libraryFilterProvider.notifier);

    return DefaultTabController(
      length: 3,
      child: AmbientScaffold(
        appBar: AppBar(
          title: _searching
              ? TextField(
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Search title, author, series…', border: InputBorder.none),
                  onChanged: (q) => notifier.update((f) => f.copyWith(query: q)),
                )
              : Text('${theme.ornament}  ${theme.libraryTitle}'),
          actions: [
            IconButton(
              tooltip: 'Search',
              icon: Icon(_searching ? Icons.close : Icons.search),
              onPressed: () {
                setState(() => _searching = !_searching);
                if (!_searching) notifier.update((f) => f.copyWith(query: ''));
              },
            ),
            IconButton(
              tooltip: 'Layout',
              icon: Icon(switch (filter.view) {
                LibraryView.grid => Icons.grid_view,
                LibraryView.list => Icons.view_list,
                LibraryView.shelf => Icons.shelves,
              }),
              onPressed: () => notifier.update(
                (f) => f.copyWith(view: LibraryView.values[(f.view.index + 1) % LibraryView.values.length]),
              ),
            ),
            PopupMenuButton<LibrarySort>(
              tooltip: 'Sort',
              icon: const Icon(Icons.sort),
              initialValue: filter.sort,
              onSelected: (s) => notifier.update((f) => f.copyWith(sort: s)),
              itemBuilder: (_) => [for (final s in LibrarySort.values) PopupMenuItem(value: s, child: Text(s.label))],
            ),
            IconButton(
              tooltip: 'Filter',
              icon: Badge(
                isLabelVisible: filter.activeCount > 0,
                label: Text('${filter.activeCount}'),
                child: const Icon(Icons.filter_list),
              ),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => const FilterSheet(),
              ),
            ),
          ],
          bottom: const TabBar(
            tabs: [Tab(text: 'Books'), Tab(text: 'Series'), Tab(text: 'Collections')],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => importBooks(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('Add books'),
        ),
        body: const TabBarView(children: [_BooksTab(), _SeriesTab(), _CollectionsTab()]),
      ),
    );
  }
}

Future<void> importBooks(BuildContext context, WidgetRef ref) async {
  final progress = ValueNotifier<(int, int, String)>((0, 0, ''));
  final messenger = ScaffoldMessenger.of(context);
  var dialogOpen = false;
  final service = ref.read(importServiceProvider);
  try {
    final report = await service.pickAndImport(
      onProgress: (done, total, name) {
        progress.value = (done, total, name);
        if (!dialogOpen && total > 0 && done < total && context.mounted) {
          dialogOpen = true;
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => _ImportProgressDialog(progress: progress),
          );
        }
      },
    );
    if (dialogOpen && context.mounted) Navigator.of(context, rootNavigator: true).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(report.summary),
        action: report.failed.isEmpty
            ? null
            : SnackBarAction(
                label: 'Details',
                onPressed: () {
                  if (!context.mounted) return;
                  showDialog<void>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Some files failed'),
                      content: Text(report.failed.entries.map((e) => '${e.key}\n  ${e.value}').join('\n\n')),
                    ),
                  );
                },
              ),
      ),
    );
    if (report.added.isNotEmpty) await ref.read(achievementServiceProvider).check();
  } catch (e) {
    if (dialogOpen && context.mounted) Navigator.of(context, rootNavigator: true).pop();
    messenger.showSnackBar(SnackBar(content: Text('Import failed: $e')));
  }
}

class _ImportProgressDialog extends StatelessWidget {
  const _ImportProgressDialog({required this.progress});

  final ValueNotifier<(int, int, String)> progress;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Importing books'),
    content: ValueListenableBuilder(
      valueListenable: progress,
      builder: (_, v, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(value: v.$2 == 0 ? null : v.$1 / v.$2),
          const SizedBox(height: 12),
          Text('${v.$1 + 1 > v.$2 ? v.$2 : v.$1 + 1} of ${v.$2}', style: Theme.of(context).textTheme.labelMedium),
          Text(v.$3, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    ),
  );
}

class _BooksTab extends ConsumerWidget {
  const _BooksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(booksProvider);
    final books = ref.watch(filteredBooksProvider);
    final filter = ref.watch(libraryFilterProvider);

    if (all.isLoading) return const Center(child: CircularProgressIndicator());
    if ((all.value ?? []).isEmpty) return const _EmptyLibrary();

    final reading = onePerWork(
      (all.value ?? []).where((b) => b.status == ReadingStatus.reading).sortedBy((b) => b.lastOpenedAt ?? b.addedAt).reversed.toList(),
    ).take(10).toList();
    final showContinue = reading.isNotEmpty && filter.activeCount == 0 && filter.query.isEmpty;

    return CustomScrollView(
      slivers: [
        if (showContinue) ...[
          const SliverToBoxAdapter(child: SectionTitle('Continue reading')),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 190,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: reading.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, i) => _ContinueCard(book: reading[i]),
              ),
            ),
          ),
          SliverToBoxAdapter(child: SectionTitle('All books · ${books.length}')),
        ],
        if (books.isEmpty)
          const SliverFillRemaining(hasScrollBody: false, child: Center(child: Text('No books match the filter'))),
        switch (filter.view) {
          LibraryView.grid => SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 140,
                childAspectRatio: 0.48,
                crossAxisSpacing: 14,
                mainAxisSpacing: 10,
              ),
              itemCount: books.length,
              itemBuilder: (_, i) => _GridItem(book: books[i]),
            ),
          ),
          LibraryView.list => SliverPadding(
            padding: const EdgeInsets.only(bottom: 96),
            sliver: SliverList.builder(itemCount: books.length, itemBuilder: (_, i) => BookListTile(book: books[i])),
          ),
          LibraryView.shelf => _ShelfSliver(books: books),
        },
      ],
    );
  }
}

class _EmptyLibrary extends ConsumerWidget {
  const _EmptyLibrary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final theme = ref.watch(appThemeProvider);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(theme.ornament, style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text('Your library is empty', style: t.textTheme.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Add EPUB, PDF, FB2, TXT, HTML or CBZ files.\n'
              'Long-press a book to rename it, change its cover or delete it.\n'
              'Every book you finish unlocks something new.',
              textAlign: TextAlign.center,
              style: t.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => importBooks(context, ref),
              icon: const Icon(Icons.file_open),
              label: const Text('Import books'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => context.push('/read/${book.id}'),
    onLongPress: () => showBookActions(context, book),
    child: SizedBox(
      width: 100,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BookCover(book: book, width: 100),
          const SizedBox(height: 4),
          Text('${(book.progress * 100).round()}%', style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    ),
  );
}

class _GridItem extends StatelessWidget {
  const _GridItem({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.push('/book/${book.id}'),
      onLongPress: () => showBookActions(context, book),
      child: LayoutBuilder(
        builder: (context, c) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(tag: 'cover-${book.id}', child: BookCover(book: book, width: c.maxWidth)),
            const SizedBox(height: 6),
            Expanded(
              child: ClipRect(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.labelLarge),
                    if (book.author.isNotEmpty)
                      Text(book.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                    WorkBadges(book: book),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BookListTile extends StatelessWidget {
  const BookListTile({super.key, required this.book, this.leadingIndex});

  final Book book;
  final String? leadingIndex;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final format = BookFormat.tryParse(book.format)?.label ?? book.format;
    return ListTile(
      onTap: () => context.push('/book/${book.id}'),
      onLongPress: () => showBookActions(context, book),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingIndex != null)
            SizedBox(width: 28, child: Text(leadingIndex!, style: t.titleMedium, textAlign: TextAlign.center)),
          BookCover(book: book, width: 42, radius: 4, showProgress: false),
        ],
      ),
      title: Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [book.author, if (book.year != null) '${book.year}', format].where((s) => s.isNotEmpty).join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          WorkBadges(book: book),
          if (book.progress > 0 && book.status != ReadingStatus.finished)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: LinearProgressIndicator(value: book.progress, minHeight: 3),
            ),
        ],
      ),
      trailing: book.status == ReadingStatus.finished
          ? Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary)
          : book.favorite
          ? const Icon(Icons.favorite, color: Colors.redAccent, size: 18)
          : null,
    );
  }
}

class WorkBadges extends ConsumerWidget {
  const WorkBadges({super.key, required this.book});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editions = ref.watch(editionsByWorkProvider)[workOf(book)] ?? [book];
    final timesRead = ref.watch(statsProvider).timesReadByWork[workOf(book)] ?? 0;
    final languages = editions.map((b) => b.language).nonNulls.toSet().map((l) => l.toUpperCase()).toList()..sort();
    final multi = editions.length > 1;
    if (!multi && timesRead < 2) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.primary);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (multi)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.translate, size: 12, color: style?.color),
                const SizedBox(width: 3),
                Text(languages.length > 1 ? languages.join('·') : '${editions.length}', style: style),
              ],
            ),
          if (timesRead >= 2)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.replay, size: 12, color: style?.color),
                const SizedBox(width: 2),
                Text('×$timesRead', style: style),
              ],
            ),
        ],
      ),
    );
  }
}

class _ShelfSliver extends ConsumerWidget {
  const _ShelfSliver({required this.books});

  final List<Book> books;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(appThemeProvider);
    final width = MediaQuery.sizeOf(context).width;
    const coverWidth = 78.0;
    final perShelf = ((width - 32) / (coverWidth + 12)).floor().clamp(2, 12);
    final shelves = books.slices(perShelf).toList();
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 96, top: 8),
      sliver: SliverList.builder(
        itemCount: shelves.length,
        itemBuilder: (context, i) => _Shelf(books: shelves[i], theme: theme, coverWidth: coverWidth),
      ),
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({required this.books, required this.theme, required this.coverWidth});

  final List<Book> books;
  final ThemePackage theme;
  final double coverWidth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final b in books)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: GestureDetector(
                      onTap: () => context.push('/book/${b.id}'),
                      onLongPress: () => showBookActions(context, b),
                      child: BookCover(book: b, width: coverWidth, radius: 3),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            height: 16,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: theme.shelfColors,
              ),
              borderRadius: BorderRadius.circular(3),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 6))],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeriesTab extends ConsumerWidget {
  const _SeriesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(statsProvider).series;
    if (series.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No series yet.\nSeries are detected from book metadata, or you can set them in “Edit details”.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      itemCount: series.length,
      itemBuilder: (context, i) {
        final s = series[i];
        return Card(
          child: InkWell(
            onTap: () => context.push('/series/${Uri.encodeComponent(s.name)}'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  SizedBox(
                    width: 90,
                    height: 84,
                    child: Stack(
                      children: [
                        for (final (j, b) in s.books.take(3).indexed.toList().reversed)
                          Positioned(left: j * 18.0, child: BookCover(book: b, width: 54, radius: 3, showProgress: false)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.name, style: Theme.of(context).textTheme.titleMedium),
                        Text('${s.author} · ${s.books.length} books', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: s.fraction, minHeight: 5, borderRadius: BorderRadius.circular(4)),
                        const SizedBox(height: 4),
                        Text('${s.finished} of ${s.books.length} read', style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CollectionsTab extends ConsumerWidget {
  const _CollectionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(collectionsProvider).value ?? const [];
    final entries = ref.watch(collectionEntriesProvider).value ?? const [];
    final books = {for (final b in ref.watch(booksProvider).value ?? const <Book>[]) b.id: b};
    final repo = ref.read(libraryRepositoryProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.favorite, color: Colors.redAccent),
            title: const Text('Favourites'),
            subtitle: Text('${books.values.where((b) => b.favorite).length} books'),
            onTap: () {
              ref.read(libraryFilterProvider.notifier).update((f) => f.cleared().copyWith(favoritesOnly: true));
              DefaultTabController.of(context).animateTo(0);
            },
          ),
        ),
        for (final c in collections)
          Card(
            child: ListTile(
              leading: const Icon(Icons.collections_bookmark_outlined),
              title: Text(c.name),
              subtitle: Text('${entries.where((e) => e.collectionId == c.id && books.containsKey(e.bookId)).length} books'),
              onTap: () {
                ref.read(libraryFilterProvider.notifier).update((f) => f.cleared().copyWith(collectionId: () => c.id));
                DefaultTabController.of(context).animateTo(0);
              },
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'rename') {
                    final name = await promptText(context, title: 'Rename collection', initial: c.name);
                    if (name != null && name.isNotEmpty) await repo.renameCollection(c.id, name);
                  } else {
                    await repo.deleteCollection(c.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final name = await promptText(context, title: 'New collection');
            if (name != null && name.isNotEmpty) await repo.createCollection(name);
          },
          icon: const Icon(Icons.add),
          label: const Text('New collection'),
        ),
      ],
    );
  }
}

Future<String?> promptText(BuildContext context, {required String title, String initial = '', String? hint}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('OK')),
      ],
    ),
  );
}

class FilterSheet extends ConsumerWidget {
  const FilterSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(libraryFilterProvider);
    final n = ref.read(libraryFilterProvider.notifier);
    final books = ref.watch(booksProvider).value ?? const <Book>[];
    final collections = ref.watch(collectionsProvider).value ?? const [];

    List<String> distinct(Iterable<String?> values) =>
        values.nonNulls.where((v) => v.isNotEmpty).toSet().sorted((a, b) => a.compareTo(b));

    final formats = distinct(books.map((b) => b.format));
    final languages = distinct(books.map((b) => b.language));
    final genres = distinct(books.expand((b) => splitGenres(b.genres)));
    final series = distinct(books.map((b) => b.seriesName));
    final authors = distinct(books.expand((b) => splitAuthors(b.author)));

    Widget chips<T>(String title, List<T> values, T? selected, String Function(T) label, void Function(T?) onSelect) {
      if (values.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 6),
            child: Text(title, style: Theme.of(context).textTheme.titleSmall),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final v in values)
                FilterChip(
                  label: Text(label(v)),
                  selected: v == selected,
                  onSelected: (on) => onSelect(on ? v : null),
                ),
            ],
          ),
        ],
      );
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Row(
            children: [
              Text('Filters', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              TextButton(onPressed: () => n.update((f) => f.cleared()), child: const Text('Clear all')),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Favourites only'),
            value: filter.favoritesOnly,
            onChanged: (v) => n.update((f) => f.copyWith(favoritesOnly: v)),
          ),
          chips<ReadingStatus>(
            'Status',
            ReadingStatus.values,
            filter.status,
            (s) => switch (s) {
              ReadingStatus.notStarted => 'Not started',
              ReadingStatus.reading => 'Reading',
              ReadingStatus.finished => 'Finished',
            },
            (v) => n.update((f) => f.copyWith(status: () => v)),
          ),
          chips<String>(
            'Format',
            formats,
            filter.format,
            (s) => BookFormat.tryParse(s)?.label ?? s,
            (v) => n.update((f) => f.copyWith(format: () => v)),
          ),
          chips<String>('Genre', genres, filter.genre, (s) => s, (v) => n.update((f) => f.copyWith(genre: () => v))),
          chips<String>('Series', series, filter.series, (s) => s, (v) => n.update((f) => f.copyWith(series: () => v))),
          chips<String>('Author', authors, filter.author, (s) => s, (v) => n.update((f) => f.copyWith(author: () => v))),
          chips<String>(
            'Language',
            languages,
            filter.language,
            languageName,
            (v) => n.update((f) => f.copyWith(language: () => v)),
          ),
          chips<int>(
            'Collection',
            collections.map((c) => c.id).toList(),
            filter.collectionId,
            (id) => collections.firstWhere((c) => c.id == id).name,
            (v) => n.update((f) => f.copyWith(collectionId: () => v)),
          ),
        ],
      ),
    );
  }
}
