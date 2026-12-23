import 'dart:async';

import '../../data/repositories/library_repository.dart';
import '../../data/repositories/reading_repository.dart';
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

  void dispose() => _controller.close();
}
