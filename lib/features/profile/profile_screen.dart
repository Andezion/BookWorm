import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/models/settings.dart';
import '../../domain/services/statistics.dart';
import '../../shared/widgets.dart';
import '../../themes/engine/theme_package.dart';
import '../../themes/engine/themed_background.dart';
import '../achievements/achievement_catalog.dart';
import '../library/library_screen.dart' show promptText;

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value ?? const ProfileSettings();
    final pTheme = ref.watch(profileThemeProvider);
    final typography = ref.watch(typographyProvider);
    final stats = ref.watch(statsProvider);
    final unlocked = ref.watch(unlockedAchievementsProvider).value ?? const {};

    return Theme(
      data: pTheme.toThemeData(typography: typography),
      child: Builder(
        builder: (context) {
          final t = Theme.of(context);
          final level = stats.level;
          final from = ReadingStats.xpForLevel(level);
          final to = ReadingStats.xpForLevel(level + 1);
          final recent = unlocked.entries.sortedBy((e) => e.value).reversed.take(6).map((e) => achievementById(e.key)).nonNulls;

          return ThemedBackground(
            theme: pTheme,
            child: AmbientScaffold(
              appBar: AppBar(
                title: const Text('Profile'),
                actions: [
                  IconButton(tooltip: 'Settings', icon: const Icon(Icons.settings_outlined), onPressed: () => context.push('/settings')),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  _Header(profile: profile, theme: pTheme, level: level, xp: stats.xp, from: from, to: to),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: () => context.push('/customize'),
                      icon: const Icon(Icons.palette_outlined),
                      label: const Text('Customize'),
                    ),
                  ),
                  const SectionTitle('Reading life'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(child: StatTile(label: 'Books', value: '${stats.finishedBooks.length}', icon: Icons.menu_book)),
                        const SizedBox(width: 8),
                        Expanded(child: StatTile(label: 'Pages', value: '${stats.totalPages}', icon: Icons.description)),
                        const SizedBox(width: 8),
                        Expanded(child: StatTile(label: 'Trophies', value: '${unlocked.length}', icon: Icons.emoji_events)),
                      ],
                    ),
                  ),
                  if (stats.genreCounts.isNotEmpty) ...[
                    const SectionTitle('Favourite genres'),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [for (final g in stats.genreCounts.keys.take(6)) Chip(label: Text(g))],
                      ),
                    ),
                  ],
                  if (stats.authorCounts.isNotEmpty) ...[
                    const SectionTitle('Favourite authors'),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final a in stats.authorCounts.entries.take(5))
                            Chip(avatar: const Icon(Icons.person, size: 16), label: Text('${a.key} · ${a.value}')),
                        ],
                      ),
                    ),
                  ],
                  SectionTitle(
                    'Recent achievements',
                    trailing: TextButton(onPressed: () => context.go('/awards'), child: const Text('All')),
                  ),
                  if (recent.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text('Finish your first book to earn your first trophy and a new theme.', style: t.textTheme.bodyMedium),
                    )
                  else
                    SizedBox(
                      height: 110,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final a in recent)
                            Container(
                              width: 96,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              child: Card(
                                margin: EdgeInsets.zero,
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(a.icon, style: const TextStyle(fontSize: 30)),
                                      const SizedBox(height: 4),
                                      Text(a.title, maxLines: 2, textAlign: TextAlign.center, style: t.textTheme.labelSmall),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.profile, required this.theme, required this.level, required this.xp, required this.from, required this.to});

  final ProfileSettings profile;
  final ThemePackage theme;
  final int level;
  final int xp;
  final int from;
  final int to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(theme.cardRadius + 6),
          gradient: LinearGradient(
            colors: [theme.primary.withValues(alpha: 0.35), theme.secondary.withValues(alpha: 0.25)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: theme.primary.withValues(alpha: 0.5)),
        ),
        child: Column(
          children: [
            GestureDetector(
              onTap: () => _changeAvatar(context, ref),
              child: ProfileAvatar(profile: profile, size: 112),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final name = await promptText(context, title: 'Your name', initial: profile.username);
                if (name != null && name.isNotEmpty) await updateProfile(ref, (p) => p.copyWith(username: name));
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(profile.username, style: t.textTheme.headlineSmall),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit, size: 16),
                ],
              ),
            ),
            Text('${theme.ornament}  Level $level reader  ${theme.ornament}', style: t.textTheme.titleSmall),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: to == from ? 1 : ((xp - from) / (to - from)).clamp(0, 1).toDouble(),
              minHeight: 8,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 4),
            Text('$xp XP · ${to - xp} to level ${level + 1}', style: t.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }

  Future<void> _changeAvatar(BuildContext context, WidgetRef ref) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.photo), title: const Text('Choose a photo'), onTap: () => Navigator.pop(ctx, 'photo')),
            ListTile(leading: const Icon(Icons.emoji_emotions_outlined), title: const Text('Use an emoji'), onTap: () => Navigator.pop(ctx, 'emoji')),
          ],
        ),
      ),
    );
    if (choice == 'photo') {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024);
      if (file == null) return;
      final path = await ref.read(storageProvider).saveAvatar(await file.readAsBytes());
      await updateProfile(ref, (p) => p.copyWith(avatarPath: () => path));
    } else if (choice == 'emoji' && context.mounted) {
      const emojis = ['📚', '🦉', '🐉', '🧙', '🦊', '🐱', '🚀', '🌙', '⚡', '🏜️', '🌿', '👑', '🐺', '🦄', '☕', '🎭'];
      final e = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pick an emoji'),
          content: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in emojis)
                InkWell(onTap: () => Navigator.pop(ctx, e), child: Text(e, style: const TextStyle(fontSize: 34))),
            ],
          ),
        ),
      );
      if (e != null) await updateProfile(ref, (p) => p.copyWith(avatarEmoji: e, avatarPath: () => null));
    }
  }
}
