import 'dart:async';

import '../../data/repositories/library_repository.dart';
import '../../data/repositories/reading_repository.dart';
import '../../domain/services/known_works.dart';
import '../../domain/services/statistics.dart';
import 'achievement_catalog.dart';

class AchievementService {
  AchievementService({required this.library, required this.reading});

  final LibraryRepository library;
  final ReadingRepository reading;

  final _controller = StreamController<List<Achievement>>.broadcast();
  Future<void>? _running;

  Stream<List<Achievement>> get unlockedEvents => _controller.stream;

  Future<List<Achievement>> check() async {
    while (_running != null) {
      await _running;
    }
    final completer = Completer<void>();
    _running = completer.future;
    try {
      await recogniseLibrary();
      final stats = ReadingStats(await library.allBooks(), await reading.allSessions());
      final earned = newlyEarned(stats, await reading.unlockedIds());
      if (earned.isNotEmpty) {
        await reading.unlock(earned.map((a) => a.id));
        _controller.add(earned);
      }
      return earned;
    } finally {
      _running = null;
      completer.complete();
    }
  }

  Future<void> recogniseLibrary() async {
    final books = await library.allBooks();
    final rekeyed = <String>{};
    for (final book in books) {
      final current = book.workKey;
      if (current != null && (current.startsWith(knownWorkPrefix) || current.startsWith(manualWorkPrefix))) continue;
      if (current != null && rekeyed.contains(current)) continue; 
      final known = recogniseKnownWork(book);
      if (known == null) continue;
      final group = current == null ? [book.id] : [for (final b in books) if (b.workKey == current) b.id];
      await library.setWorkKey(group, known);
      if (current != null) rekeyed.add(current);
    }
  }

  void dispose() => _controller.close();
}
