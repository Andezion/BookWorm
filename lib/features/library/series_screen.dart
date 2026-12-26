import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../domain/services/statistics.dart';
import '../../shared/widgets.dart';
import '../../themes/engine/themed_background.dart';
import '../achievements/achievement_catalog.dart';
import 'library_screen.dart';

class SeriesScreen extends ConsumerWidget {
  const SeriesScreen({super.key, required this.seriesName});

  final String seriesName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = Uri.decodeComponent(seriesName);
    final all = ref.watch(booksProvider).value ?? const <Book>[];
    final books = sortSeries(all.where((b) => b.seriesName == name).toList());
    final progress = SeriesProgress(name, books);
    final unlocked = ref.watch(unlockedAchievementsProvider).value ?? const {};
    final known = [wizardSeries, duneSeries].where((s) => s.matchesSeriesName(name) || books.any((b) => s.indexOf(b) != null));
    final related = achievementCatalog.where((a) => known.any((k) => k.key == a.seriesKey)).toList();
    final t = Theme.of(context);

    return AmbientScaffold(
      appBar: AppBar(title: Text(name)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (progress.author.isNotEmpty) Text(progress.author, style: t.textTheme.titleMedium),
                    Text('${books.length} books in your library', style: t.textTheme.bodySmall),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: progress.fraction,
                            minHeight: 10,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text('${(progress.fraction * 100).round()}%', style: t.textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('${progress.finished} of ${books.length} finished'),
                  ],
                ),
              ),
            ),
          ),
          SectionTitle('Reading order', trailing: Text('drag to reorder', style: t.textTheme.labelSmall)),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: true,
            onReorderItem: (oldIndex, newIndex) async {
              final list = [...books];
              list.insert(newIndex, list.removeAt(oldIndex));
              final repo = ref.read(libraryRepositoryProvider);
              for (final (i, b) in list.indexed) {
                await repo.updateBook(b.id, BooksCompanion(seriesIndex: Value(i + 1.0)));
              }
            },
            children: [
              for (final (i, b) in books.indexed)
                BookListTile(key: ValueKey(b.id), book: b, leadingIndex: '${i + 1}'),
            ],
          ),
          if (related.isNotEmpty) ...[
            const SectionTitle('Series achievements'),
            for (final a in related)
              ListTile(
                leading: Text(a.icon, style: TextStyle(fontSize: 28, color: unlocked.containsKey(a.id) ? null : Colors.grey)),
                title: Text(a.title),
                subtitle: Text(a.description),
                trailing: unlocked.containsKey(a.id)
                    ? Icon(Icons.verified, color: t.colorScheme.primary)
                    : const Icon(Icons.lock_outline),
              ),
          ],
        ],
      ),
    );
  }
}
