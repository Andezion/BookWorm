import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/achievements/achievement_catalog.dart';
import '../features/achievements/achievements_screen.dart';
import '../features/library/book_detail_screen.dart';
import '../features/library/edit_book_screen.dart';
import '../features/library/library_screen.dart';
import '../features/library/series_screen.dart';
import '../features/profile/customize_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/profile/settings_screen.dart';
import '../features/reader/reader_screen.dart';
import '../features/statistics/statistics_screen.dart';
import '../shared/widgets.dart';
import '../themes/engine/theme_package.dart';
import '../themes/engine/themed_background.dart';
import '../themes/packages/builtin_themes.dart';
import 'providers.dart';

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/library',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/library', builder: (_, _) => const LibraryScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/stats', builder: (_, _) => const StatisticsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/awards', builder: (_, _) => const AchievementsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())]),
        ],
      ),
      GoRoute(
        path: '/book/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => BookDetailScreen(bookId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/book/:id/edit',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => EditBookScreen(bookId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/read/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => SuspendAmbientEffects(child: ReaderScreen(bookId: int.parse(s.pathParameters['id']!))),
      ),
      GoRoute(
        path: '/series/:name',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => SeriesScreen(seriesName: s.pathParameters['name']!),
      ),
      GoRoute(path: '/customize', parentNavigatorKey: _rootKey, builder: (_, _) => const CustomizeScreen()),
      GoRoute(path: '/settings', parentNavigatorKey: _rootKey, builder: (_, _) => const SettingsScreen()),
    ],
  );
});

class ReadStuffApp extends ConsumerWidget {
  const ReadStuffApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(appThemeProvider);
    final typography = ref.watch(typographyProvider);
    ref
      ..listen(appThemeProvider, (prev, next) {
        if (prev?.id != next.id) _restyleEverything();
      })
      ..listen(profileThemeProvider, (prev, next) {
        if (prev?.id != next.id) _restyleEverything();
      })
      ..listen(typographyProvider, (prev, next) {
        if (prev?.id != next?.id) _restyleEverything();
      });
    return MaterialApp.router(
      title: 'ReadStuff',
      debugShowCheckedModeBanner: false,
      themeAnimationStyle: AnimationStyle.noAnimation,
      theme: theme.toThemeData(typography: typography),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => MotionScope(
        level: ref.watch(motionProvider),
        child: ThemedBackground(
          theme: theme,
          child: AchievementCelebrator(child: child ?? const SizedBox()),
        ),
      ),
    );
  }
}

void _restyleEverything() {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
  });
}

class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.auto_stories_outlined), selectedIcon: Icon(Icons.auto_stories), label: 'Library'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights), label: 'Stats'),
          NavigationDestination(icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events), label: 'Awards'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class AchievementCelebrator extends ConsumerStatefulWidget {
  const AchievementCelebrator({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AchievementCelebrator> createState() => _AchievementCelebratorState();
}

class _AchievementCelebratorState extends ConsumerState<AchievementCelebrator> {
  StreamSubscription<List<Achievement>>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(achievementServiceProvider).unlockedEvents.listen(_celebrate);
    
    Future.microtask(() => ref.read(achievementServiceProvider).check());
  }

  Future<void> _celebrate(List<Achievement> list) async {
    final ctx = _rootKey.currentContext;
    if (ctx == null) return;
    for (final a in list) {
      if (!ctx.mounted) return;
      await showDialog<void>(context: ctx, builder: (_) => AchievementUnlockedDialog(achievement: a));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class AchievementUnlockedDialog extends ConsumerWidget {
  const AchievementUnlockedDialog({super.key, required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final themeReward = achievement.rewards.where((r) => r.type == RewardType.appTheme).firstOrNull;
    final newTheme = themeReward == null ? null : BuiltinThemes.byId(themeReward.id);
    return AlertDialog(
      icon: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.3, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.elasticOut,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: Text(achievement.icon, style: const TextStyle(fontSize: 56)),
      ),
      title: Column(
        children: [
          Text('Achievement unlocked!', style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary)),
          const SizedBox(height: 6),
          Text(achievement.title, textAlign: TextAlign.center),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RarityChip(achievement.rarity),
          const SizedBox(height: 12),
          Text(achievement.description, textAlign: TextAlign.center),
          if (newTheme != null) ...[
            const SizedBox(height: 16),
            _ThemeReveal(theme: newTheme),
          ],
          if (achievement.rewards.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Rewards', style: t.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final r in achievement.rewards) Text('• ${rewardLabel(r)}', textAlign: TextAlign.center),
          ],
        ],
      ),
      actions: [
        if (achievement.rewards.any((r) => r.type != RewardType.readerFont))
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              GoRouter.of(context).push('/customize');
            },
            child: const Text('Customize'),
          ),
        if (newTheme != null)
          FilledButton.icon(
            icon: const Icon(Icons.auto_awesome),
            onPressed: () {
              Navigator.of(context).pop();
              updateProfile(ref, (p) => p.withAppTheme(newTheme.id));
            },
            label: const Text('Equip theme'),
          )
        else
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Awesome')),
      ],
    );
  }
}

class _ThemeReveal extends StatelessWidget {
  const _ThemeReveal({required this.theme});

  final ThemePackage theme;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.scale(scale: 0.9 + 0.1 * v, child: child),
      ),
      child: Container(
        width: 260,
        height: 130,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.rarity.color.withValues(alpha: 0.8), width: 1.5),
          boxShadow: [BoxShadow(color: theme.primary.withValues(alpha: 0.35), blurRadius: 18)],
        ),
        child: ThemedBackground(
          theme: theme,
          showEffect: true,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(theme.ornament, style: const TextStyle(fontSize: 26)),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    theme.libraryTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                Text('New theme', style: TextStyle(color: theme.primary, fontSize: 11, letterSpacing: 1.2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
