import 'package:flutter_test/flutter_test.dart';
import 'package:readstuff/features/statistics/chart_axis.dart';

void main() {
  test('axis covers the value, ends on a tick and has few whole steps', () {
    for (final v in const [0, 1, 9, 10, 11, 23, 57, 99, 101, 640, 1234, 98765]) {
      final axis = ChartAxis.forMax(v);
      expect(axis.max, greaterThanOrEqualTo(v));
      expect(axis.max % axis.interval, 0);
      expect(axis.max ~/ axis.interval, inInclusiveRange(2, 5), reason: '$v');
    }
  });
}
