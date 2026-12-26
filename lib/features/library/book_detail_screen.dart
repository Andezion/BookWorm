import 'package:collection/collection.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../domain/models/book_metadata.dart';
import '../../domain/services/known_works.dart';
import '../../domain/services/statistics.dart';
import '../../shared/widgets.dart';
import '../../themes/engine/themed_background.dart';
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
    final editions = (ref.watch(editionsByWorkProvider)[workOf(book)] ?? [book]).sortedBy((b) => b.language ?? '~');
    final timesRead = ref.watch(statsProvider).timesReadByWork[workOf(book)] ?? 0;
    final looksFinished = book.status == ReadingStatus.reading && book.progress >= 0.97;
    final seriesBooks = book.seriesName == null
        ? const <Book>[]
        : sortSeries(all.where((b) => b.seriesName == book.seriesName).toList());
    final bookmarks = ref.watch(bookmarksProvider(book.id)).value ?? const [];
    final sessions = (ref.watch(sessionsProvider).value ?? const []).where((s) => s.bookId == book.id);
    final timeSpent = Duration(seconds: sessions.fold(0, (a, s) => a + s.durationSeconds));
    final repo = ref.read(libraryRepositoryProvider);

    return AmbientScaffold(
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
              if (book.progress > 0 || book.status == ReadingStatus.finished)
                const PopupMenuItem(value: 'restart', child: Text('Start over from page one')),
              if (book.status != ReadingStatus.finished)
                const PopupMenuItem(value: 'finish', child: Text('Mark as finished'))
              else
                const PopupMenuItem(value: 'unfinish', child: Text('Mark as unread')),
              const PopupMenuItem(value: 'identify', child: Text('Identify book…')),
              const PopupMenuItem(value: 'rename', child: Text('Rename')),
              const PopupMenuItem(value: 'edit', child: Text('Edit details')),
              const PopupMenuItem(value: 'cover', child: Text('Change cover')),
              if (book.coverFile != null) const PopupMenuItem(value: 'removeCover', child: Text('Remove cover')),
              const PopupMenuItem(value: 'collections', child: Text('Collections…')),
              const PopupMenuItem(value: 'link', child: Text('Add another language…')),
              if (editions.length > 1) const PopupMenuItem(value: 'unlink', child: Text('Separate this edition')),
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
          _LanguageSwitcher(
            book: book,
            editions: editions,
            onAdd: () => _menu(context, ref, book, 'link'),
          ),
          if (looksFinished)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Card(
                child: ListTile(
                  leading: const Text('🎉', style: TextStyle(fontSize: 28)),
                  title: const Text('Looks like you reached the end'),
                  subtitle: const Text('Mark it as finished to count it and unlock achievements.'),
                  trailing: FilledButton(onPressed: () => _menu(context, ref, book, 'finish'), child: const Text('Finished')),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () => book.status == ReadingStatus.finished
                        ? _menu(context, ref, book, 'restart')
                        : context.push('/read/${book.id}'),
                    icon: Icon(book.status == ReadingStatus.finished ? Icons.restart_alt : Icons.menu_book),
                    label: Text(switch (book.status) {
                      ReadingStatus.notStarted => 'Start reading',
                      ReadingStatus.reading => 'Continue · ${(book.progress * 100).round()}%',
                      ReadingStatus.finished => 'Read again from the start',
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
                if (timesRead > 0)
                  Chip(
                    avatar: const Icon(Icons.replay, size: 16),
                    label: Text(timesRead == 1 ? 'Read once' : 'Read $timesRead times'),
                  ),
                for (final g in splitGenres(book.genres))
                  ActionChip(label: Text(g), onPressed: () => _filterBy(context, ref, genre: g)),
              ],
            ),
          ),
          _KnownWorkTile(book: book, onTap: () => _menu(context, ref, book, 'identify')),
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
        await _addLanguage(context, ref, book);
      case 'unlink':
        await ref.read(libraryRepositoryProvider).setWorkKey([book.id], '$manualWorkPrefix${book.id}');
      case 'identify':
        await _identify(context, ref, book);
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

  Future<void> _addLanguage(BuildContext context, WidgetRef ref, Book book) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('Add “${book.title}” in another language', style: Theme.of(ctx).textTheme.titleMedium),
              subtitle: const Text('All languages share one page; switch between them at the top.'),
            ),
            ListTile(
              leading: const Icon(Icons.file_open),
              title: const Text('Import a file'),
              subtitle: const Text('EPUB, FB2, PDF… of the same book'),
              onTap: () => Navigator.pop(ctx, 'import'),
            ),
            ListTile(
              leading: const Icon(Icons.library_books),
              title: const Text('Choose from my library'),
              onTap: () => Navigator.pop(ctx, 'library'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    final repo = ref.read(libraryRepositoryProvider);
    final all = ref.read(booksProvider).value ?? const <Book>[];
    final group = [for (final b in all) if (workOf(b) == workOf(book)) b.id];

    List<int> others;
    if (choice == 'import') {
      final messenger = ScaffoldMessenger.of(context);
      final report = await ref.read(importServiceProvider).pickAndImport();
      if (report.addedIds.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(report.summary)));
        return;
      }
      others = report.addedIds;
    } else {
      final other = await _pickBook(context, all.where((b) => workOf(b) != workOf(book)).toList());
      if (other == null) return;
      others = [for (final b in all) if (workOf(b) == workOf(other)) b.id];
    }

    final keys = [
      book.workKey,
      for (final id in others) all.where((b) => b.id == id).firstOrNull?.workKey,
    ].nonNulls;
    final key = keys.where((k) => k.startsWith(knownWorkPrefix)).firstOrNull ??
        (book.workKey != null && !book.workKey!.startsWith(manualWorkPrefix) ? book.workKey! : 'work:${book.id}');
    await repo.setWorkKey([...group, ...others], key);
    await ref.read(achievementServiceProvider).check();
  }

  Future<void> _identify(BuildContext context, WidgetRef ref, Book book) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _IdentifySheet(current: book.workKey),
    );
    if (result == null) return;
    final repo = ref.read(libraryRepositoryProvider);
    final all = ref.read(booksProvider).value ?? const <Book>[];
    final group = [for (final b in all) if (workOf(b) == workOf(book)) b.id];
    if (result == 'none') {
      await repo.setWorkKey(group, '$manualWorkPrefix${book.id}');
      return;
    }
    await repo.setWorkKey(group, result);
    final known = describeKnownWork(result);
    if (known != null && book.seriesName == null) {
      final (series, index) = known;
      await repo.updateBook(
        book.id,
        BooksCompanion(seriesName: Value(series.displayName), seriesIndex: Value(index.toDouble())),
      );
    }
    await ref.read(achievementServiceProvider).check();
  }

  Future<Book?> _pickBook(BuildContext context, List<Book> all) => showModalBottomSheet<Book>(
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
}

class _LanguageSwitcher extends StatelessWidget {
  const _LanguageSwitcher({required this.book, required this.editions, required this.onAdd});

  final Book book;
  final List<Book> editions;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final langs = editions.map((e) => e.language).toList();
    String label(Book e) {
      final lang = languageName(e.language);
      final dup = langs.where((l) => l == e.language).length > 1;
      return dup ? '$lang · ${BookFormat.tryParse(e.format)?.label ?? e.format}' : lang;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(Icons.translate, size: 18, color: Theme.of(context).colorScheme.outline),
          if (editions.length > 1)
            for (final e in editions)
              ChoiceChip(
                label: Text(label(e)),
                selected: e.id == book.id,
                avatar: hasBeenRead(e) ? const Icon(Icons.check, size: 16) : null,
                onSelected: e.id == book.id ? null : (_) => context.pushReplacement('/book/${e.id}'),
              )
          else
            Chip(label: Text(languageName(book.language))),
          ActionChip(
            avatar: const Icon(Icons.add, size: 18),
            label: const Text('Language'),
            tooltip: 'Add this book in another language',
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

class _KnownWorkTile extends StatelessWidget {
  const _KnownWorkTile({required this.book, required this.onTap});

  final Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final known = describeKnownWork(book.workKey);
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        child: ListTile(
          onTap: onTap,
          leading: Text(known?.$1.icon ?? '❔', style: const TextStyle(fontSize: 24)),
          title: Text(
            known == null ? 'Not linked to a known series' : '${known.$1.displayName} · Book ${known.$2}',
            style: t.textTheme.titleSmall,
          ),
          subtitle: Text(
            known == null
                ? 'Is this a book from a series with achievements? Tap to identify it.'
                : '${known.$1.bookNames[known.$2]} — counts toward ${known.$1.displayName} achievements in any language.',
          ),
          trailing: Text(known == null ? 'Identify' : 'Change', style: TextStyle(color: t.colorScheme.primary)),
        ),
      ),
    );
  }
}

class _IdentifySheet extends StatelessWidget {
  const _IdentifySheet({required this.current});

  final String? current;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (_, scroll) => ListView(
        controller: scroll,
        children: [
          const ListTile(
            title: Text('Which book is this?'),
            subtitle: Text('Linked books unlock series achievements, whatever language or title the file has.'),
          ),
          for (final s in knownSeries)
            ExpansionTile(
              leading: Text(s.icon, style: const TextStyle(fontSize: 22)),
              title: Text(s.displayName),
              initiallyExpanded: current?.startsWith('$knownWorkPrefix${s.key}#') ?? false,
              children: [
                for (final MapEntry(key: i, value: name) in s.bookNames.entries)
                  ListTile(
                    leading: CircleAvatar(radius: 14, child: Text('$i', style: const TextStyle(fontSize: 12))),
                    title: Text(name),
                    trailing: current == s.workKey(i) ? const Icon(Icons.check_circle) : null,
                    onTap: () => Navigator.pop(context, s.workKey(i)),
                  ),
              ],
            ),
          ListTile(
            leading: const Icon(Icons.block),
            title: const Text('None of these'),
            subtitle: const Text('Stop recognising this book automatically'),
            onTap: () => Navigator.pop(context, 'none'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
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
