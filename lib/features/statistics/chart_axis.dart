import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

class ChartAxis {
  const ChartAxis(this.max, this.interval);

  factory ChartAxis.forMax(int value) {
    final top = math.max(10, value);
    var magnitude = 1;
    while (true) {
      for (final step in const [1, 2, 5]) {
        final interval = step * magnitude;
        final ticks = (top / interval).ceil();
        if (ticks <= 5) return ChartAxis(ticks * interval, interval);
      }
      magnitude *= 10;
    }
  }

  final int max;
  final int interval;

  AxisTitles get titles => AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      interval: interval.toDouble(),
      reservedSize: 42,
      getTitlesWidget: (value, meta) => SideTitleWidget(
        meta: meta,
        child: Text('${value.floor()}', maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 11)),
      ),
    ),
  );
}
