import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/storage/book_storage.dart';
import '../data/repositories/library_repository.dart';
import '../data/repositories/reading_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../domain/models/settings.dart';
import '../domain/services/statistics.dart';
import '../features/achievements/achievement_catalog.dart';
import '../features/achievements/achievement_service.dart';
import '../features/library/import_service.dart';
import '../themes/engine/theme_package.dart';
import '../themes/packages/builtin_themes.dart';

final storageProvider = Provider<BookStorage>((ref) => throw UnimplementedError('storage not initialised'));

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final libraryRepositoryProvider = Provider((ref) => LibraryRepository(ref.watch(databaseProvider)));
final readingRepositoryProvider = Provider((ref) => ReadingRepository(ref.watch(databaseProvider)));
final settingsRepositoryProvider = Provider((ref) => SettingsRepository(ref.watch(databaseProvider)));

final booksProvider = StreamProvider<List<Book>>((ref) => ref.watch(libraryRepositoryProvider).watchBooks());

final bookProvider = StreamProvider.family<Book?, int>(
  (ref, id) => ref.watch(libraryRepositoryProvider).watchBook(id),
);

final sessionsProvider = StreamProvider<List<ReadingSession>>(
  (ref) => ref.watch(readingRepositoryProvider).watchSessions(),
);

final collectionsProvider = StreamProvider<List<BookCollection>>(
  (ref) => ref.watch(libraryRepositoryProvider).watchCollections(),
);

final collectionEntriesProvider = StreamProvider<List<CollectionEntry>>(
  (ref) => ref.watch(libraryRepositoryProvider).watchCollectionEntries(),
);

final bookmarksProvider = StreamProvider.family<List<Bookmark>, int>(
  (ref, bookId) => ref.watch(readingRepositoryProvider).watchBookmarks(bookId),
);

final unlockedAchievementsProvider = StreamProvider<Map<String, DateTime>>(
  (ref) => ref
      .watch(readingRepositoryProvider)
      .watchUnlocked()
      .map((list) => {for (final a in list) a.achievementId: a.unlockedAt}),
);

final statsProvider = Provider<ReadingStats>((ref) {
  final books = ref.watch(booksProvider).value ?? const <Book>[];
  final sessions = ref.watch(sessionsProvider).value ?? const <ReadingSession>[];
  return ReadingStats(books, sessions);
});

const profileKey = 'profile';
const readerSettingsKey = 'reader';
const goalsKey = 'goals';

final profileProvider = StreamProvider<ProfileSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).watchJson(profileKey).map(ProfileSettings.fromJson),
);

final readerSettingsProvider = StreamProvider<ReaderSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).watchJson(readerSettingsKey).map(ReaderSettings.fromJson),
);

final goalsProvider = StreamProvider<ReadingGoals>(
  (ref) => ref.watch(settingsRepositoryProvider).watchJson(goalsKey).map(ReadingGoals.fromJson),
);

Future<void> updateProfile(WidgetRef ref, ProfileSettings Function(ProfileSettings) change) async {
  final repo = ref.read(settingsRepositoryProvider);
  final current = ProfileSettings.fromJson(await repo.readJson(profileKey));
  await repo.writeJson(profileKey, change(current).toJson());
}

Future<void> updateReaderSettings(WidgetRef ref, ReaderSettings Function(ReaderSettings) change) async {
  final repo = ref.read(settingsRepositoryProvider);
  final current = ReaderSettings.fromJson(await repo.readJson(readerSettingsKey));
  await repo.writeJson(readerSettingsKey, change(current).toJson());
}

class Unlocks {
  Unlocks(Set<String> achievementIds) : _rewards = rewardsFor(achievementIds);

  final Map<RewardType, Set<String>> _rewards;

  bool theme(String id) => BuiltinThemes.freeIds.contains(id) || _rewards[RewardType.appTheme]!.contains(id);
  bool typography(String id) =>
      BuiltinTypography.freeIds.contains(id) || _rewards[RewardType.typography]!.contains(id);
  bool frame(String id) => BuiltinFrames.freeIds.contains(id) || _rewards[RewardType.frame]!.contains(id);
  bool readerFont(String family) =>
      ReaderFonts.free.contains(family) || _rewards[RewardType.readerFont]!.contains(family);
}

final unlocksProvider = Provider<Unlocks>(
  (ref) => Unlocks(ref.watch(unlockedAchievementsProvider).value?.keys.toSet() ?? const {}),
);

final appThemeProvider = Provider<ThemePackage>((ref) {
  final profile = ref.watch(profileProvider).value ?? const ProfileSettings();
  final unlocks = ref.watch(unlocksProvider);
  final id = unlocks.theme(profile.appThemeId) ? profile.appThemeId : 'classic';
  return BuiltinThemes.byId(id);
});

final profileThemeProvider = Provider<ThemePackage>((ref) {
  final profile = ref.watch(profileProvider).value ?? const ProfileSettings();
  final unlocks = ref.watch(unlocksProvider);
  final id = profile.profileThemeId;
  if (id != null && unlocks.theme(id)) return BuiltinThemes.byId(id);
  return ref.watch(appThemeProvider);
});

final motionProvider = Provider<MotionLevel>((ref) {
  final profile = ref.watch(profileProvider).value ?? const ProfileSettings();
  return MotionLevel.byName(profile.motion);
});

final typographyProvider =Provider<TypographyPack?>((ref) {
  final profile = ref.watch(profileProvider).value ?? const ProfileSettings();
  final id = profile.typographyId;
  if (id == null || !ref.watch(unlocksProvider).typography(id)) return null;
  return BuiltinTypography.byId(id);
});

final achievementServiceProvider = Provider<AchievementService>((ref) {
  final service = AchievementService(
    library: ref.watch(libraryRepositoryProvider),
    reading: ref.watch(readingRepositoryProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

final importServiceProvider = Provider<ImportService>(
  (ref) => ImportService(
    storage: ref.watch(storageProvider),
    library: ref.watch(libraryRepositoryProvider),
  ),
);
