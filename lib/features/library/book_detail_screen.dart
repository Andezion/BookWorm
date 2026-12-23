import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../domain/models/book_metadata.dart';
import '../../domain/services/statistics.dart';
import '../../shared/widgets.dart';
import 'book_actions.dart';
import 'library_filter.dart';

class BookDetailScreen extends ConsumerWidget {
  const BookDetailScreen({super.key, required this.bookId});

  final int bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(bookProvider(bookId));
    final book = async.value;
    if (book == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: async.isLoading ? const CircularProgressIndicator() : const Text('Book not found')),
      );
    }
    final t = Theme.of(context);
    final all = ref.watch(booksProvider).value ?? const <Book>[];
    final editions = all.where((b) => b.id != book.id && b.workKey != null && b.workKey == book.workKey).toList();
    final seriesBooks = book.seriesName == null
        ? const <Book>[]
        : sortSeries(all.where((b) => b.seriesName == book.seriesName).toList());
    final bookmarks = ref.watch(bookmarksProvider(book.id)).value ?? const [];
    final sessions = (ref.watch(sessionsProvider).value ?? const []).where((s) => s.bookId == book.id);
    final timeSpent = Duration(seconds: sessions.fold(0, (a, s) => a + s.durationSeconds));
    final repo = ref.read(libraryRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: book.favorite ? 'Remove from favourites' : 'Add to favourites',
            icon: Icon(book.favorite ? Icons.favorite : Icons.favorite_border, color: book.favorite ? Colors.redAccent : null),
            onPressed: () => repo.updateBook(book.id, BooksCompanion(favorite: Value(!book.favorite))),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => _menu(context, ref, book, v),
            itemBuilder: (_) => [
              if (book.status != ReadingStatus.finished)
                const PopupMenuItem(value: 'finish', child: Text('Mark as finished'))
              else
                const PopupMenuItem(value: 'unfinish', child: Text('Mark as unread')),
              const PopupMenuItem(value: 'rename', child: Text('Rename')),
              const PopupMenuItem(value: 'edit', child: Text('Edit details')),
              const PopupMenuItem(value: 'cover', child: Text('Change cover')),
              if (book.coverFile != null) const PopupMenuItem(value: 'removeCover', child: Text('Remove cover')),
              const PopupMenuItem(value: 'collections', child: Text('Collections…')),
              const PopupMenuItem(value: 'link', child: Text('Link language edition…')),
              const PopupMenuItem(value: 'delete', child: Text('Delete from library')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _menu(context, ref, book, 'cover'),
                  child: Hero(tag: 'cover-${book.id}', child: BookCover(book: book, width: 130)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => _menu(context, ref, book, 'rename'),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: book.title),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Icon(Icons.edit, size: 18, color: t.colorScheme.outline),
                                ),
                              ),
                            ],
                          ),
                          style: t.textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (book.author.isNotEmpty) Text(book.author, style: t.textTheme.titleMedium),
                      if (book.year != null) Text('${book.year}', style: t.textTheme.bodyMedium),
                      if (book.seriesName != null) ...[
                        const SizedBox(height: 8),
                        ActionChip(
                          avatar: const Icon(Icons.layers, size: 18),
                          label: Text(
                            book.seriesIndex == null
                                ? book.seriesName!
                                : '${book.seriesName} #${_fmtIndex(book.seriesIndex!)}',
                          ),
                          onPressed: () => context.push('/series/${Uri.encodeComponent(book.seriesName!)}'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () => context.push('/read/${book.id}'),
                    icon: const Icon(Icons.menu_book),
                    label: Text(switch (book.status) {
                      ReadingStatus.notStarted => 'Start reading',
                      ReadingStatus.reading => 'Continue · ${(book.progress * 100).round()}%',
                      ReadingStatus.finished => 'Read again',
                    }),
                  ),
                ),
              ],
            ),
          ),
          if (book.progress > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: LinearProgressIndicator(value: book.progress, minHeight: 6, borderRadius: BorderRadius.circular(4)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Chip(label: Text(BookFormat.tryParse(book.format)?.label ?? book.format)),
                Chip(label: Text('${book.pageCount} pages${BookFormat.tryParse(book.format)?.reflowable ?? true ? ' (est.)' : ''}')),
                if (book.language != null) Chip(label: Text(languageName(book.language))),
                for (final g in splitGenres(book.genres))
                  ActionChip(label: Text(g), onPressed: () => _filterBy(context, ref, genre: g)),
              ],
            ),
          ),
          if (editions.isNotEmpty) ...[
            const SectionTitle('Other language editions'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final e in editions)
                    ActionChip(
                      avatar: const Icon(Icons.translate, size: 18),
                      label: Text('${languageName(e.language)} · ${e.title}'),
                      onPressed: () => context.pushReplacement('/book/${e.id}'),
                    ),
                ],
              ),
            ),
          ],
          if ((book.description ?? '').isNotEmpty) ...[
            const SectionTitle('About'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _ExpandableText(book.description!),
            ),
          ],
          if (seriesBooks.length > 1) ...[
            SectionTitle(
              'In this series',
              trailing: TextButton(
                onPressed: () => context.push('/series/${Uri.encodeComponent(book.seriesName!)}'),
                child: const Text('Open series'),
              ),
            ),
            SizedBox(
              height: 150,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: seriesBooks.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final b = seriesBooks[i];
                  return GestureDetector(
                    onTap: b.id == book.id ? null : () => context.pushReplacement('/book/${b.id}'),
                    child: Opacity(
                      opacity: b.id == book.id ? 1 : 0.8,
                      child: BookCover(book: b, width: 90),
                    ),
                  );
                },
              ),
            ),
          ],
          const SectionTitle('Your reading'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: StatTile(label: 'Time spent', value: formatDuration(timeSpent), icon: Icons.timer)),
                const SizedBox(width: 8),
                Expanded(child: StatTile(label: 'Sessions', value: '${sessions.length}', icon: Icons.event_note)),
                const SizedBox(width: 8),
                Expanded(child: StatTile(label: 'Bookmarks', value: '${bookmarks.length}', icon: Icons.bookmark)),
              ],
            ),
          ),
          const SectionTitle('File'),
          ListTile(
            dense: true,
            title: Text('Added ${DateFormat.yMMMd().format(book.addedAt)}'),
            subtitle: Text(
              '${formatBytes(book.fileSize)} · SHA-256 ${book.fileHash.substring(0, 12)}…'
              '${book.finishedAt != null ? '\nFinished ${DateFormat.yMMMd().format(book.finishedAt!)}' : ''}',
            ),
          ),
        ],
      ),
    );
  }

  static String _fmtIndex(double i) => i == i.roundToDouble() ? '${i.round()}' : '$i';

  void _filterBy(BuildContext context, WidgetRef ref, {required String genre}) {
    ref.read(libraryFilterProvider.notifier).update((f) => f.cleared().copyWith(genre: () => genre));
    context.go('/library');
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, Book book, String action) async {
    if (!context.mounted) return;
    switch (action) {
      case 'link':
        await _linkEdition(context, ref, book);
      case 'delete':
        final ok = await confirmDeleteBook(context, book);
        if (!ok) return;
        await ref.read(storageProvider).deleteBook(fileName: book.fileName, hash: book.fileHash, cover: book.coverFile);
        await ref.read(libraryRepositoryProvider).deleteBook(book.id);
        if (context.mounted) context.pop();
      default:
        await runBookAction(context, ProviderScope.containerOf(context, listen: false), book, action);
    }
  }

  Future<void> _linkEdition(BuildContext context, WidgetRef ref, Book book) async {
    final all = (ref.read(booksProvider).value ?? const <Book>[]).where((b) => b.id != book.id).toList();
    final other = await showModalBottomSheet<Book>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        builder: (_, scroll) => ListView(
          controller: scroll,
          children: [
            const ListTile(title: Text('Choose the same book in another language')),
            for (final b in all)
              ListTile(
                leading: BookCover(book: b, width: 36, radius: 3, showProgress: false),
                title: Text(b.title),
                subtitle: Text('${b.author} · ${languageName(b.language)}'),
                onTap: () => Navigator.pop(ctx, b),
              ),
          ],
        ),
      ),
    );
    if (other == null) return;
    final key = book.workKey ?? 'work:${book.id}';
    final repo = ref.read(libraryRepositoryProvider);
    await repo.updateBook(book.id, BooksCompanion(workKey: Value(key)));
    await repo.updateBook(other.id, BooksCompanion(workKey: Value(key)));
  }
}

class _ExpandableText extends StatefulWidget {
  const _ExpandableText(this.text);

  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => setState(() => _open = !_open),
    child: AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: Text(
        widget.text,
        maxLines: _open ? null : 5,
        overflow: _open ? TextOverflow.visible : TextOverflow.fade,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
      ),
    ),
  );
}

class BookCollectionsSheet extends ConsumerWidget {
  const BookCollectionsSheet({super.key, required this.bookId});

  final int bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(collectionsProvider).value ?? const [];
    final entries = ref.watch(collectionEntriesProvider).value ?? const [];
    final repo = ref.read(libraryRepositoryProvider);
    return ListView(
      shrinkWrap: true,
      children: [
        if (collections.isEmpty)
          const ListTile(title: Text('No collections yet. Create one in Library → Collections.')),
        for (final c in collections)
          CheckboxListTile(
            title: Text(c.name),
            value: entries.any((e) => e.collectionId == c.id && e.bookId == bookId),
            onChanged: (v) => repo.setInCollection(c.id, bookId, v ?? false),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}
