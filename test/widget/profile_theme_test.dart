import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readstuff/app/app.dart';
import 'package:readstuff/app/providers.dart';
import 'package:readstuff/core/database/app_database.dart';
import 'package:readstuff/data/repositories/settings_repository.dart';
import 'package:readstuff/features/achievements/achievement_catalog.dart';
import 'package:readstuff/features/achievements/achievement_service.dart';
import 'package:readstuff/features/profile/profile_screen.dart';
import 'package:readstuff/themes/engine/themed_background.dart';

class _MemorySettings implements SettingsRepository {
  _MemorySettings(this.data);

  final Map<String, Map<String, Object?>> data;
  final _changes = StreamController<String>.broadcast(sync: true);

  @override
  AppDatabase get db => throw UnimplementedError();

  @override
  Future<Map<String, Object?>> readJson(String key) async => data[key] ?? {};

  @override
  Stream<Map<String, Object?>> watchJson(String key) => Stream.multi((c) {
    c.add(data[key] ?? {});
    final sub = _changes.stream.where((k) => k == key).listen((_) => c.add(data[key]!));
    c.onCancel = sub.cancel;
  });

  @override
  Future<void> writeJson(String key, Map<String, Object?> value) async {
    data[key] = value;
    _changes.add(key);
  }
}

class _NoAchievements implements AchievementService {
  @override
  Stream<List<Achievement>> get unlockedEvents => const Stream.empty();

  @override
  Future<List<Achievement>> check() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(SettingsRepository settings) => ProviderScope(
  overrides: [
    settingsRepositoryProvider.overrideWithValue(settings),
    achievementServiceProvider.overrideWithValue(_NoAchievements()),
    booksProvider.overrideWith((_) => Stream.value(const <Book>[])),
    sessionsProvider.overrideWith((_) => Stream.value(const <ReadingSession>[])),
    collectionsProvider.overrideWith((_) => Stream.value(const <BookCollection>[])),
    collectionEntriesProvider.overrideWith((_) => Stream.value(const <CollectionEntry>[])),
    unlockedAchievementsProvider.overrideWith((_) => Stream.value({'first_book': DateTime(2026), 'wizard_1': DateTime(2026)})),
  ],
  child: const ReadStuffApp(),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final pinned in [null, 'first_chapter']) {
    testWidgets('profile follows a newly chosen app theme (previous profile theme: $pinned)', (tester) async {
      tester.view
        ..physicalSize = const Size(420, 1400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final settings = _MemorySettings({
        profileKey: {'motion': 'off', 'profileThemeId': pinned},
      });
      await tester.pumpWidget(_app(settings));
      Future<void> settle() => _settle(tester);

      String shown() => tester
          .widget<ThemedBackground>(
            find.descendant(of: find.byType(ProfileScreen), matching: find.byType(ThemedBackground)).first,
          )
          .theme
          .id;

      await settle();
      await tester.tap(find.text('Profile'));
      await settle();
      expect(shown(), pinned ?? 'classic');

      await tester.tap(find.text('Customize'));
      await settle();
      await tester.tap(find.text('Midnight Ink').first);
      await settle();
      await tester.pageBack();
      await settle();
      expect(shown(), 'midnight');
    });
  }

  testWidgets('animation stays below the app bar and tabs and above the navigation bar', (tester) async {
    tester.view
      ..physicalSize = const Size(420, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_MemorySettings({
      profileKey: {'motion': 'full', 'appThemeId': 'wizard_beginning'},
    })));
    await _settle(tester);
    expect(find.byType(AmbientEffectLayer), findsOneWidget);
    var area = tester.getRect(find.byType(AmbientEffectLayer));
    expect(area.top, greaterThanOrEqualTo(tester.getRect(find.byType(TabBar)).bottom));
    expect(area.bottom, lessThanOrEqualTo(tester.getRect(find.byType(NavigationBar)).top));

    for (final tab in ['Stats', 'Awards', 'Profile']) {
      await tester.tap(find.text(tab));
      await _settle(tester);
      expect(find.byType(AmbientEffectLayer), findsOneWidget, reason: tab);
      area = tester.getRect(find.byType(AmbientEffectLayer));
      expect(area.top, greaterThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom), reason: tab);
    }
  });
}
