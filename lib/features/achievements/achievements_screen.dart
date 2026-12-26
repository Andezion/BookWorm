import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../shared/widgets.dart';
import '../../themes/engine/themed_background.dart';
import '../../themes/packages/builtin_themes.dart';
import 'achievement_catalog.dart';

String rewardLabel(Reward r) => switch (r.type) {
  RewardType.appTheme => 'Theme: ${BuiltinThemes.byId(r.id).name}',
  RewardType.typography => 'Typography: ${BuiltinTypography.byId(r.id)?.name ?? r.id}',
  RewardType.frame => 'Avatar frame: ${BuiltinFrames.byId(r.id).name}',
  RewardType.readerFont => 'Reader font: ${r.id}',
};

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(unlockedAchievementsProvider).value ?? const {};
    final stats = ref.watch(statsProvider);
    final t = Theme.of(context);
    final total = achievementCatalog.length;

    return AmbientScaffold(
      appBar: AppBar(title: const Text('Achievements')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Text('🏆', style: TextStyle(fontSize: 40)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${unlocked.length} of $total unlocked', style: t.textTheme.titleMedium),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: unlocked.length / total,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          for (final category in AchievementCategory.values) ...[
            SectionTitle(category.label),
            for (final a in achievementCatalog.where((a) => a.category == category))
              _AchievementTile(
                achievement: a,
                unlockedAt: unlocked[a.id],
                progress: a.evaluate(stats),
              ),
          ],
        ],
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement, required this.unlockedAt, required this.progress});

  final Achievement achievement;
  final DateTime? unlockedAt;
  final AchievementProgress progress;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final done = unlockedAt != null;
    final secret = achievement.hidden && !done;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: done ? achievement.rarity.color : Colors.transparent, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: done
                      ? RadialGradient(colors: [achievement.rarity.color.withValues(alpha: 0.5), Colors.transparent])
                      : null,
                  color: done ? null : t.colorScheme.onSurface.withValues(alpha: 0.06),
                ),
                child: secret
                    ? const Icon(Icons.help_outline, size: 30)
                    : Opacity(
                        opacity: done ? 1 : 0.35,
                        child: Text(achievement.icon, style: const TextStyle(fontSize: 30)),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(secret ? 'Secret achievement' : achievement.title, style: t.textTheme.titleSmall),
                        ),
                        RarityChip(achievement.rarity),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(secret ? 'Keep reading to discover it…' : achievement.description, style: t.textTheme.bodySmall),
                    if (!done && !secret && progress.target > 1) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: LinearProgressIndicator(
                              value: progress.fraction,
                              minHeight: 5,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${progress.current.round()} / ${progress.target.round()}', style: t.textTheme.labelSmall),
                        ],
                      ),
                    ],
                    if (achievement.rewards.isNotEmpty && !secret) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final r in achievement.rewards)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              avatar: Icon(done ? Icons.redeem : Icons.lock_outline, size: 14),
                              label: Text(rewardLabel(r), style: const TextStyle(fontSize: 11)),
                            ),
                        ],
                      ),
                    ],
                    if (done)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Unlocked ${DateFormat.yMMMd().format(unlockedAt!)}',
                          style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.primary),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
