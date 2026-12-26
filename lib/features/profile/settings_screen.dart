import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show DataClass;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../domain/models/settings.dart';
import '../../shared/color_picker.dart';
import '../../shared/widgets.dart';
import '../../themes/engine/themed_background.dart';
import 'reader_appearance_screen.dart';

final _storageStatsProvider = FutureProvider.autoDispose<(int, int)>((ref) async {
  final storage = ref.watch(storageProvider);
  return (await storage.librarySizeBytes(), await storage.cacheSizeBytes());
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sizes = ref.watch(_storageStatsProvider);
    final books = ref.watch(booksProvider).value ?? const <Book>[];
    return AmbientScaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const SectionTitle('Reading'),
          ListTile(
            leading: const Icon(Icons.text_fields),
            title: const Text('Reading appearance'),
            subtitle: const Text('Text size, font, weight, italic, spacing, page & text colours'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReaderAppearanceScreen())),
          ),
          const ListTile(
            leading: Icon(Icons.auto_fix_high),
            title: Text('Automatic text cleanup'),
            subtitle: Text(
              'Extra spaces, broken hyphenation, stray symbols and empty lines are fixed when a book is added. '
              'Your original file is kept unchanged.',
            ),
            isThreeLine: true,
          ),
          const SectionTitle('Library'),
          const _CoverColorSettings(),
          const SectionTitle('Storage'),
          ListTile(
            leading: const Icon(Icons.library_books_outlined),
            title: Text('${books.length} books'),
            subtitle: Text(sizes.when(
              data: (s) => 'Originals & covers: ${formatBytes(s.$1)}\nParsed-book cache: ${formatBytes(s.$2)}',
              loading: () => 'Calculating…',
              error: (e, _) => '$e',
            )),
            isThreeLine: true,
          ),
          ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Clear reading cache'),
            subtitle: const Text('Parsed books are rebuilt (and re-cleaned) from the originals on next open'),
            onTap: () async {
              await ref.read(storageProvider).clearCache();
              ref.invalidate(_storageStatsProvider);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cache cleared')));
            },
          ),
          const SectionTitle('Backup'),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('Export library data'),
            subtitle: const Text('Metadata, progress, sessions, bookmarks, achievements and profile as JSON'),
            onTap: () => _export(context, ref),
          ),
          const SectionTitle('About'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('ReadStuff'),
            subtitle: Text('Works fully offline. Your books never leave the device.'),
          ),
        ],
      ),
    );
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    final messenger = ScaffoldMessenger.of(context);
    Map<String, Object?> rowJson(DataClass row) => row.toJson();
    final data = {
      'app': 'readstuff',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'books': (await db.select(db.books).get()).map(rowJson).toList(),
      'collections': (await db.select(db.bookCollections).get()).map(rowJson).toList(),
      'collectionEntries': (await db.select(db.collectionEntries).get()).map(rowJson).toList(),
      'sessions': (await db.select(db.readingSessions).get()).map(rowJson).toList(),
      'bookmarks': (await db.select(db.bookmarks).get()).map(rowJson).toList(),
      'achievements': (await db.select(db.unlockedAchievements).get()).map(rowJson).toList(),
      'settings': (await db.select(db.keyValues).get()).map(rowJson).toList(),
    };
    final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent(' ').convert(data)));
    final name = 'readstuff-backup-${DateFormat('yyyyMMdd-HHmm').format(DateTime.now())}.json';
    final uri = await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: 'application/json');
    messenger.showSnackBar(SnackBar(content: Text(uri == null ? 'Export cancelled' : 'Exported $name')));
  }
}

class _CoverColorSettings extends ConsumerWidget {
  const _CoverColorSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value ?? const ProfileSettings();
    final base = profile.coverColor == null ? null : Color(profile.coverColor!);
    final ink = profile.coverTextColor == null ? Colors.white : Color(profile.coverTextColor!);
    final t = Theme.of(context);

    Widget preview(List<Color> colors) => Container(
      width: 44,
      height: 66,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4, offset: const Offset(1, 2))],
      ),
      child: Text('Aa', style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 12)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Text('Covers for books without a picture', style: t.textTheme.bodySmall),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: base == null
                ? [
                    for (final c in const [Color(0xFF355C7D), Color(0xFF7B4397), Color(0xFF134E5E), Color(0xFFB24592)])
                      preview(GeneratedCover.gradientFrom(c)),
                  ]
                : [preview(GeneratedCover.gradientFrom(base))],
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.shuffle),
          title: const Text('Different colour for every book'),
          value: base == null,
          onChanged: (auto) => updateProfile(
            ref,
            (p) => p.copyWith(coverColor: () => auto ? null : const Color(0xFF355C7D).toARGB32()),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.format_color_fill),
          title: const Text('Cover colour'),
          enabled: base != null,
          trailing: _Swatch(base ?? Colors.grey),
          onTap: () async {
            final c = await pickColor(context, title: 'Cover colour', initial: base ?? const Color(0xFF355C7D));
            if (c != null) await updateProfile(ref, (p) => p.copyWith(coverColor: () => c.toARGB32()));
          },
        ),
        ListTile(
          leading: const Icon(Icons.format_color_text),
          title: const Text('Cover text colour'),
          trailing: _Swatch(ink),
          onTap: () async {
            final c = await pickColor(context, title: 'Cover text colour', initial: ink);
            if (c != null) await updateProfile(ref, (p) => p.copyWith(coverTextColor: () => c.toARGB32()));
          },
          onLongPress: () => updateProfile(ref, (p) => p.copyWith(coverTextColor: () => null)),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.grey.withValues(alpha: 0.6)),
    ),
  );
}
