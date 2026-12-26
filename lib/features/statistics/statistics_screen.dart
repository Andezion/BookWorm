import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/models/settings.dart';
import '../../domain/services/statistics.dart';
import '../../shared/widgets.dart';
import '../../themes/engine/themed_background.dart';
import 'chart_axis.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(statsProvider);
    final goals = ref.watch(goalsProvider).value ?? const ReadingGoals();
    final t = Theme.of(context);

    return AmbientScaffold(
      appBar: AppBar(
        title: const Text('Statistics'),
        actions: [
          IconButton(
            tooltip: 'Edit goals',
            icon: const Icon(Icons.flag_outlined),
            onPressed: () => showDialog<void>(context: context, builder: (_) => GoalsDialog(goals: goals)),
          ),
          IconButton(
            tooltip: 'Reset statistics',
            icon: const Icon(Icons.restart_alt),
            onPressed: () => _confirmReset(context, ref),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            
            child: StatGrid(
              children: [
                StatTile(label: 'Books read', value: '${s.finishedBooks.length}', icon: Icons.menu_book),
                StatTile(label: 'Pages', value: NumberFormat.compact().format(s.totalPages), icon: Icons.description),
                StatTile(label: 'Time', value: formatDuration(Duration(seconds: s.totalSeconds)), icon: Icons.timer),
                StatTile(label: 'Pages / hour', value: '${s.pagesPerHour.floor()}', icon: Icons.speed),
                StatTile(label: 'Streak', value: '${s.currentStreak} d', icon: Icons.local_fire_department),
                StatTile(label: 'Best streak', value: '${s.longestStreak} d', icon: Icons.whatshot),
              ],
            ),
          ),
          const SectionTitle('Goals'),
          _GoalsCard(stats: s, goals: goals),
          const SectionTitle('Pages, last 14 days'),
          _PagesChart(stats: s),
          const SectionTitle('Activity'),
          _Heatmap(stats: s),
          const SectionTitle('Books finished'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: StatTile(label: 'This week', value: '${s.booksThisWeek}')),
                const SizedBox(width: 8),
                Expanded(child: StatTile(label: 'This month', value: '${s.booksThisMonth}')),
                const SizedBox(width: 8),
                Expanded(child: StatTile(label: 'This year', value: '${s.booksThisYear}')),
              ],
            ),
          ),
          if (s.averageTimePerBook != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Average time per book: ${formatDuration(s.averageTimePerBook!)}', style: t.textTheme.bodyMedium),
            ),
          const SectionTitle('Monthly pages'),
          _MonthlyChart(stats: s),
          const SectionTitle('Reading speed (pages / hour, weekly)'),
          _SpeedChart(stats: s),
          if (s.genreCounts.isNotEmpty) ...[
            const SectionTitle('Genres'),
            _GenrePie(counts: s.genreCounts),
          ],
          if (s.authorCounts.isNotEmpty) ...[
            const SectionTitle('Top authors'),
            for (final e in s.authorCounts.entries.take(5))
              ListTile(dense: true, leading: const Icon(Icons.person_outline), title: Text(e.key), trailing: Text('${e.value} books')),
          ],
          if (s.series.isNotEmpty) ...[
            const SectionTitle('Series progress'),
            for (final x in s.series)
              ListTile(
                onTap: () => context.push('/series/${Uri.encodeComponent(x.name)}'),
                title: Text(x.name),
                subtitle: LinearProgressIndicator(value: x.fraction, minHeight: 5, borderRadius: BorderRadius.circular(4)),
                trailing: Text('${x.finished}/${x.books.length}'),
              ),
          ],
          if (s.longestFinished != null) ...[
            const SectionTitle('Records'),
            ListTile(
              dense: true,
              leading: const Icon(Icons.height),
              title: Text('Longest: ${s.longestFinished!.title}'),
              trailing: Text('${s.longestFinished!.pageCount} p.'),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.short_text),
              title: Text('Shortest: ${s.shortestFinished!.title}'),
              trailing: Text('${s.shortestFinished!.pageCount} p.'),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final reading = ref.read(readingRepositoryProvider);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Reset statistics?'),
      content: const Text(
        'All reading time, pages, streaks and XP will be erased, and finished books will become unread.\n\n'
        'Your books, bookmarks, achievements and the place in books you are still reading are kept.\n\n'
        'This cannot be undone.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
            foregroundColor: Theme.of(ctx).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Reset'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await reading.resetStatistics();
    messenger.showSnackBar(const SnackBar(content: Text('Statistics reset')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Reset failed: $e')));
  }
}

class _GoalsCard extends StatelessWidget {
  const _GoalsCard({required this.stats, required this.goals});

  final ReadingStats stats;
  final ReadingGoals goals;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, num value, num target) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text('$value / $target', style: Theme.of(context).textTheme.labelLarge),
              if (value >= target) const Padding(padding: EdgeInsets.only(left: 6), child: Text('✅')),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: target == 0 ? 1 : (value / target).clamp(0, 1).toDouble(),
            minHeight: 8,
            borderRadius: BorderRadius.circular(6),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              row('Minutes today', stats.minutesToday, goals.dailyMinutes),
              row('Pages today', stats.pagesToday, goals.dailyPages),
              row('Books this month', stats.booksThisMonth, goals.monthlyBooks),
              row('Books this year', stats.booksThisYear, goals.yearlyBooks),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Goals are just for fun: missing a day never resets your progress.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GoalsDialog extends ConsumerStatefulWidget {
  const GoalsDialog({super.key, required this.goals});

  final ReadingGoals goals;

  @override
  ConsumerState<GoalsDialog> createState() => _GoalsDialogState();
}

class _GoalsDialogState extends ConsumerState<GoalsDialog> {
  late var _g = widget.goals;

  @override
  Widget build(BuildContext context) {
    Widget stepper(String label, int value, int step, ValueChanged<int> onChanged) => Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(onPressed: value > step ? () => onChanged(value - step) : null, icon: const Icon(Icons.remove)),
        SizedBox(width: 36, child: Text('$value', textAlign: TextAlign.center)),
        IconButton(onPressed: () => onChanged(value + step), icon: const Icon(Icons.add)),
      ],
    );
    return AlertDialog(
      title: const Text('Reading goals'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          stepper('Minutes / day', _g.dailyMinutes, 5, (v) => setState(() => _g = _copy(dailyMinutes: v))),
          stepper('Pages / day', _g.dailyPages, 5, (v) => setState(() => _g = _copy(dailyPages: v))),
          stepper('Books / month', _g.monthlyBooks, 1, (v) => setState(() => _g = _copy(monthlyBooks: v))),
          stepper('Books / year', _g.yearlyBooks, 1, (v) => setState(() => _g = _copy(yearlyBooks: v))),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            await ref.read(settingsRepositoryProvider).writeJson(goalsKey, _g.toJson());
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }

  ReadingGoals _copy({int? dailyMinutes, int? dailyPages, int? monthlyBooks, int? yearlyBooks}) => ReadingGoals(
    dailyMinutes: dailyMinutes ?? _g.dailyMinutes,
    dailyPages: dailyPages ?? _g.dailyPages,
    monthlyBooks: monthlyBooks ?? _g.monthlyBooks,
    yearlyBooks: yearlyBooks ?? _g.yearlyBooks,
  );
}

class _PagesChart extends StatelessWidget {
  const _PagesChart({required this.stats});

  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = dayOf(stats.now);
    final days = [for (var i = 13; i >= 0; i--) DateTime(today.year, today.month, today.day - i)];
    final values = [for (final d in days) stats.pagesByDay[d] ?? 0];
    final axis = ChartAxis.forMax(values.fold(0, math.max));
    return SizedBox(
      height: 180,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
        child: BarChart(
          BarChartData(
            maxY: axis.max.toDouble(),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                  '${DateFormat.MMMd().format(days[group.x])}\n${rod.toY.floor()} pages',
                  TextStyle(color: scheme.onInverseSurface, fontSize: 12),
                ),
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: axis.titles,
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, meta) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(DateFormat.E().format(days[v.toInt()]).substring(0, 1), style: const TextStyle(fontSize: 11)),
                  ),
                ),
              ),
            ),
            barGroups: [
              for (final (i, v) in values.indexed)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: v.toDouble(),
                      width: 12,
                      color: i == values.length - 1 ? scheme.secondary : scheme.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthlyChart extends StatelessWidget {
  const _MonthlyChart({required this.stats});

  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = stats.pagesByMonth();
    final axis = ChartAxis.forMax(data.map((e) => e.$2).fold(0, math.max));
    return SizedBox(
      height: 160,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
        child: BarChart(
          BarChartData(
            maxY: axis.max.toDouble(),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: axis.titles,
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, _) => Text(DateFormat.MMM().format(data[v.toInt()].$1), style: const TextStyle(fontSize: 11)),
                ),
              ),
            ),
            barGroups: [
              for (final (i, e) in data.indexed)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(toY: e.$2.toDouble(), width: 22, color: scheme.tertiary, borderRadius: BorderRadius.circular(4)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeedChart extends StatelessWidget {
  const _SpeedChart({required this.stats});

  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final trend = [for (final v in stats.speedTrend()) v.floor()];
    final axis = ChartAxis.forMax(trend.fold(0, math.max));
    return SizedBox(
      height: 150,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 24, 0),
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: axis.max.toDouble(),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              bottomTitles: const AxisTitles(),
              leftTitles: axis.titles,
            ),
            lineBarsData: [
              LineChartBarData(
                isCurved: true,
                preventCurveOverShooting: true,
                color: scheme.primary,
                barWidth: 3,
                dotData: const FlDotData(show: true),
                belowBarData: BarAreaData(show: true, color: scheme.primary.withValues(alpha: 0.15)),
                spots: [for (final (i, v) in trend.indexed) FlSpot(i.toDouble(), v.toDouble())],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GenrePie extends StatelessWidget {
  const _GenrePie({required this.counts});

  final Map<String, int> counts;

  static const _colors = [
    Color(0xFF5B8FF9),
    Color(0xFF5AD8A6),
    Color(0xFFF6BD16),
    Color(0xFFE8684A),
    Color(0xFF6DC8EC),
    Color(0xFF9270CA),
    Color(0xFFFF9D4D),
  ];

  @override
  Widget build(BuildContext context) {
    final top = counts.entries.take(6).toList();
    final rest = counts.entries.skip(6).fold(0, (a, e) => a + e.value);
    final entries = [...top.map((e) => (e.key, e.value)), if (rest > 0) ('Other', rest)];
    final total = entries.fold(0, (a, e) => a + e.$2);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            height: 150,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 34,
                sectionsSpace: 2,
                sections: [
                  for (final (i, e) in entries.indexed)
                    PieChartSectionData(
                      value: e.$2.toDouble(),
                      color: _colors[i % _colors.length],
                      radius: 36,
                      title: '${(e.$2 / total * 100).round()}%',
                      titleStyle: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, e) in entries.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Container(width: 10, height: 10, color: _colors[i % _colors.length]),
                        const SizedBox(width: 6),
                        Expanded(child: Text(e.$1, maxLines: 1, overflow: TextOverflow.ellipsis)),
                        Text('${e.$2}'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.stats});

  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const weeks = 18;
    final today = dayOf(stats.now);
    final start = today.subtract(Duration(days: today.weekday - 1 + (weeks - 1) * 7));
    final maxPages = math.max(1, stats.pagesByDay.values.fold(0, math.max));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, c) {
          final cell = ((c.maxWidth - (weeks - 1) * 3) / weeks).clamp(6.0, 18.0);
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var w = 0; w < weeks; w++)
                Padding(
                  padding: EdgeInsets.only(right: w == weeks - 1 ? 0 : 3),
                  child: Column(
                    children: [
                      for (var d = 0; d < 7; d++)
                        Builder(
                          builder: (_) {
                            final day = DateTime(start.year, start.month, start.day + w * 7 + d);
                            final pages = stats.pagesByDay[day] ?? 0;
                            final active = stats.activeDays.contains(day);
                            final future = day.isAfter(today);
                            final level = pages == 0 ? (active ? 0.25 : 0.0) : 0.25 + 0.75 * (pages / maxPages);
                            return Tooltip(
                              message: '${DateFormat.MMMd().format(day)}: $pages pages',
                              child: Container(
                                width: cell,
                                height: cell,
                                margin: const EdgeInsets.only(bottom: 3),
                                decoration: BoxDecoration(
                                  color: future
                                      ? Colors.transparent
                                      : level == 0
                                      ? scheme.onSurface.withValues(alpha: 0.08)
                                      : scheme.primary.withValues(alpha: level),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
