import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/models/settings.dart';
import '../../shared/widgets.dart';
import '../../themes/engine/theme_package.dart';
import '../../themes/engine/themed_background.dart';
import '../../themes/packages/builtin_themes.dart';
import '../achievements/achievement_catalog.dart';

class CustomizeScreen extends ConsumerWidget {
  const CustomizeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value ?? const ProfileSettings();
    final unlocks = ref.watch(unlocksProvider);

    void locked(RewardType type, String id) {
      final a = unlockerOf(type, id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(a == null ? 'Locked' : 'Locked · unlock with “${a.title}”: ${a.hidden ? '???' : a.description}')),
      );
    }

    return DefaultTabController(
      length: 4,
      child: AmbientScaffold(
        appBar: AppBar(
          title: const Text('Customize'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [Tab(text: 'App theme'), Tab(text: 'Profile theme'), Tab(text: 'Typography'), Tab(text: 'Avatar frame')],
          ),
        ),
        body: TabBarView(
          children: [
            _ThemeGrid(
              selected: profile.appThemeId,
              isUnlocked: unlocks.theme,
              leading: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome, size: 20),
                        const SizedBox(width: 8),
                        Text('Ambient animation', style: Theme.of(context).textTheme.titleSmall),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Living backgrounds and glowing frames. Paused while you read.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<MotionLevel>(
                        segments: [
                          for (final m in MotionLevel.values) ButtonSegment(value: m, label: Text(m.label)),
                        ],
                        selected: {MotionLevel.byName(profile.motion)},
                        onSelectionChanged: (s) => updateProfile(ref, (p) => p.copyWith(motion: s.first.name)),
                      ),
                    ),
                  ],
                ),
              ),
              onSelect: (id) => updateProfile(ref, (p) => p.withAppTheme(id)),
              onLocked: (id) => locked(RewardType.appTheme, id),
            ),
            _ThemeGrid(
              selected: profile.profileThemeId ?? '',
              isUnlocked: unlocks.theme,
              leading: ListTile(
                leading: const Icon(Icons.link),
                title: const Text('Same as app theme'),
                trailing: profile.profileThemeId == null ? const Icon(Icons.check_circle) : null,
                onTap: () => updateProfile(ref, (p) => p.copyWith(profileThemeId: () => null)),
              ),
              onSelect: (id) => updateProfile(ref, (p) => p.copyWith(profileThemeId: () => id)),
              onLocked: (id) => locked(RewardType.appTheme, id),
            ),
            ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: ListTile(
                    title: const Text('Theme default'),
                    subtitle: const Text('Use the fonts that come with the equipped theme'),
                    trailing: profile.typographyId == null ? const Icon(Icons.check_circle) : null,
                    onTap: () => updateProfile(ref, (p) => p.copyWith(typographyId: () => null)),
                  ),
                ),
                for (final ty in BuiltinTypography.all)
                  Card(
                    child: ListTile(
                      enabled: true,
                      leading: unlocks.typography(ty.id) ? null : const Icon(Icons.lock),
                      title: Text(ty.name, style: _font(ty.headingFont, 20)),
                      subtitle: Text('The quick brown fox reads a book.', style: _font(ty.bodyFont, 14)),
                      trailing: profile.typographyId == ty.id ? const Icon(Icons.check_circle) : RarityChip(ty.rarity),
                      onTap: () => unlocks.typography(ty.id)
                          ? updateProfile(ref, (p) => p.copyWith(typographyId: () => ty.id))
                          : locked(RewardType.typography, ty.id),
                    ),
                  ),
              ],
            ),
            GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: 3,
              mainAxisSpacing: 16,
              crossAxisSpacing: 12,
              childAspectRatio: 0.72,
              children: [
                for (final f in BuiltinFrames.all)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => unlocks.frame(f.id)
                        ? updateProfile(ref, (p) => p.copyWith(frameId: f.id))
                        : locked(RewardType.frame, f.id),
                    child: Opacity(
                      opacity: unlocks.frame(f.id) ? 1 : 0.4,
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              FramedAvatar(frame: f, size: 76, avatarPath: profile.avatarPath, emoji: profile.avatarEmoji),
                              if (!unlocks.frame(f.id)) const Positioned(right: 0, top: 0, child: Icon(Icons.lock, size: 18)),
                              if (profile.frameId == f.id)
                                const Positioned(right: 0, top: 0, child: Icon(Icons.check_circle, size: 20)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(f.name, textAlign: TextAlign.center, maxLines: 2, style: Theme.of(context).textTheme.labelMedium),
                          RarityChip(f.rarity),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static TextStyle? _font(String family, double size) {
    try {
      return GoogleFonts.getFont(family, fontSize: size);
    } on Exception {
      return TextStyle(fontSize: size);
    }
  }
}

class _ThemeGrid extends StatelessWidget {
  const _ThemeGrid({required this.selected, required this.isUnlocked, required this.onSelect, required this.onLocked, this.leading});

  final String selected;
  final bool Function(String) isUnlocked;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onLocked;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        if (leading != null) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(8), child: Card(child: leading))),
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.count(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.78,
            children: [
              for (final theme in BuiltinThemes.all)
                _ThemePreview(
                  theme: theme,
                  selected: theme.id == selected,
                  unlocked: isUnlocked(theme.id),
                  onTap: () => isUnlocked(theme.id) ? onSelect(theme.id) : onLocked(theme.id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.theme, required this.selected, required this.unlocked, required this.onTap});

  final ThemePackage theme;
  final bool selected;
  final bool unlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    TextStyle? font(String f, double size, {FontWeight? weight}) {
      try {
        return GoogleFonts.getFont(f, fontSize: size, color: theme.onSurface, fontWeight: weight);
      } on Exception {
        return TextStyle(fontSize: size, color: theme.onSurface, fontWeight: weight);
      }
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? theme.primary : theme.rarity.color.withValues(alpha: 0.6), width: selected ? 3 : 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ThemedBackground(
              theme: theme,
              showEffect: true,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${theme.ornament} ${theme.libraryTitle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: font(theme.headingFont, 12, weight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final c in [theme.primary, theme.secondary, theme.primary.withValues(alpha: 0.6)])
                          Container(
                            width: 26,
                            height: 38,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
                          ),
                      ],
                    ),
                    Container(
                      height: 6,
                      margin: const EdgeInsets.only(top: 2),
                      decoration: BoxDecoration(gradient: LinearGradient(colors: theme.shelfColors), borderRadius: BorderRadius.circular(2)),
                    ),
                    const Spacer(),
                    Text(theme.name, maxLines: 2, style: font(theme.headingFont, 13, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(theme.tagline, maxLines: 2, overflow: TextOverflow.ellipsis, style: font(theme.bodyFont, 10)),
                    const SizedBox(height: 6),
                    RarityChip(theme.rarity),
                  ],
                ),
              ),
            ),
            if (!unlocked)
              Container(
                color: Colors.black.withValues(alpha: 0.55),
                alignment: Alignment.center,
                child: const Icon(Icons.lock, color: Colors.white, size: 36),
              ),
            if (theme.effect != ThemeEffect.none)
              Positioned(
                right: 10,
                bottom: 12,
                child: Tooltip(
                  message: 'Animated theme',
                  child: Icon(Icons.auto_awesome, size: 16, color: theme.rarity.color),
                ),
              ),
            if (selected)
              Positioned(right: 8, top: 8, child: Icon(Icons.check_circle, color: theme.primary)),
          ],
        ),
      ),
    );
  }
}
