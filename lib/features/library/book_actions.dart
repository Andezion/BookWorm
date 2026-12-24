import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../domain/models/book_metadata.dart';
import '../../shared/widgets.dart';
import 'book_detail_screen.dart' show BookCollectionsSheet;
import 'library_screen.dart' show promptText;

Future<void> showBookActions(BuildContext context, Book book) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _BookActionsSheet(bookId: book.id),
  );
  if (action == null || !context.mounted) return;
  final container = ProviderScope.containerOf(context, listen: false);
  final current = await container.read(libraryRepositoryProvider).getBook(book.id);
  if (current == null || !context.mounted) return;
  await runBookAction(context, container, current, action);
}

Future<void> runBookAction(BuildContext context, ProviderContainer container, Book book, String action) async {
  final repo = container.read(libraryRepositoryProvider);
  final storage = container.read(storageProvider);
  final messenger = ScaffoldMessenger.of(context);

  switch (action) {
    case 'read':
      await context.push('/read/${book.id}');
    case 'details':
      await context.push('/book/${book.id}');
    case 'rename':
      final name = await promptText(context, title: 'Rename book', initial: book.title, hint: 'Book title');
      if (name == null || name.isEmpty || name == book.title) return;
      await repo.updateBook(book.id, BooksCompanion(title: Value(name)));
      messenger.showSnackBar(SnackBar(content: Text('Renamed to “$name”')));
    case 'author':
      final author = await promptText(context, title: 'Change author', initial: book.author, hint: 'Comma separated');
      if (author == null || author == book.author) return;
      await repo.updateBook(book.id, BooksCompanion(author: Value(author)));
    case 'edit':
      await context.push('/book/${book.id}/edit');
    case 'cover':
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200);
      if (file == null) return;
      final name = await storage.saveCover(book.fileHash, await file.readAsBytes(), custom: true);
      if (name == null) {
        messenger.showSnackBar(const SnackBar(content: Text('Could not read that image')));
        return;
      }
      await repo.updateBook(book.id, BooksCompanion(coverFile: Value(name)));
      if (book.coverFile != null && book.coverFile != name) await storage.deleteCover(book.coverFile!);
    case 'removeCover':
      await repo.updateBook(book.id, const BooksCompanion(coverFile: Value(null)));
      if (book.coverFile != null) await storage.deleteCover(book.coverFile!);
    case 'favorite':
      await repo.updateBook(book.id, BooksCompanion(favorite: Value(!book.favorite)));
    case 'finish':
      await repo.markFinished(book.id);
      await container.read(achievementServiceProvider).check();
    case 'unfinish':
      await repo.markUnread(book.id);
    case 'restart':
      await repo.restart(book.id);
      if (context.mounted) await context.push('/read/${book.id}');
    case 'collections':
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => BookCollectionsSheet(bookId: book.id),
      );
    case 'delete':
      final ok = await confirmDeleteBook(context, book);
      if (!ok) return;
      await storage.deleteBook(fileName: book.fileName, hash: book.fileHash, cover: book.coverFile);
      await repo.deleteBook(book.id);
      messenger.showSnackBar(SnackBar(content: Text('“${book.title}” deleted')));
  }
}

Future<bool> confirmDeleteBook(BuildContext context, Book book) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete “${book.title}”?'),
        content: const Text(
          'The file, its reading position and bookmarks will be removed. '
          'Pages and reading time stay in your statistics, and unlocked achievements are permanent.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;

class _BookActionsSheet extends ConsumerWidget {
  const _BookActionsSheet({required this.bookId});

  final int bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(bookProvider(bookId)).value;
    if (book == null) return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()));
    final t = Theme.of(context);
    final format = BookFormat.tryParse(book.format)?.label ?? book.format;

    Widget item(IconData icon, String label, String action, {Color? color}) => ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: color == null ? null : TextStyle(color: color)),
      onTap: () => Navigator.pop(context, action),
    );

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  BookCover(book: book, width: 48, radius: 4, showProgress: false),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(book.title, style: t.textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                        Text(
                          [if (book.author.isNotEmpty) book.author, format, formatBytes(book.fileSize)].join(' · '),
                          style: t.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            item(Icons.menu_book, book.progress > 0 ? 'Continue reading' : 'Read', 'read'),
            item(Icons.info_outline, 'Details', 'details'),
            item(Icons.drive_file_rename_outline, 'Rename', 'rename'),
            item(Icons.person_outline, 'Change author', 'author'),
            item(Icons.edit_note, 'Edit all details', 'edit'),
            item(Icons.image_outlined, 'Change cover', 'cover'),
            if (book.coverFile != null) item(Icons.hide_image_outlined, 'Remove cover', 'removeCover'),
            item(
              book.favorite ? Icons.favorite : Icons.favorite_border,
              book.favorite ? 'Remove from favourites' : 'Add to favourites',
              'favorite',
            ),
            if (book.progress > 0 || book.status == ReadingStatus.finished)
              item(Icons.restart_alt, book.status == ReadingStatus.finished ? 'Read again from the start' : 'Start over', 'restart'),
            if (book.status != ReadingStatus.finished)
              item(Icons.check_circle_outline, 'Mark as finished', 'finish')
            else
              item(Icons.undo, 'Mark as unread', 'unfinish'),
            item(Icons.collections_bookmark_outlined, 'Collections…', 'collections'),
            const Divider(height: 1),
            item(Icons.delete_outline, 'Delete from library', 'delete', color: t.colorScheme.error),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
