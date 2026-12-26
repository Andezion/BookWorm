import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readstuff/themes/engine/theme_effects.dart';
import 'package:readstuff/themes/engine/theme_package.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final effect in ThemeEffect.values) {
    test('${effect.name} paints at any time and size without errors', () {
      final time = ValueNotifier<double>(0);
      for (final size in const [Size(390, 844), Size(160, 200), Size(1280, 800)]) {
        final painter = EffectPainter(effect: effect, time: time, density: 1, fadeTop: 24);
        for (final t in const [0.0, 7.3, 61.7, 3600.0]) {
          time.value = t;
          final recorder = ui.PictureRecorder();
          painter.paint(Canvas(recorder), size);
          recorder.endRecording().dispose();
        }
      }
    });
  }

  test('particles are spread evenly, without clusters', () {
    for (final salt in const [1, 12, 23, 61, 163]) {
      for (final n in const [12, 16, 40, 90]) {
        final quarters = List.filled(4, 0);
        for (var i = 0; i < n; i++) {
          final p = EffectPainter.spread(i, salt);
          expect(p.dx, inInclusiveRange(0, 1));
          expect(p.dy, inInclusiveRange(0, 1));
          quarters[(p.dx < 0.5 ? 0 : 1) + (p.dy < 0.5 ? 0 : 2)]++;
        }
        for (final q in quarters) {
          expect(q, inInclusiveRange((n / 4 * 0.5).floor(), (n / 4 * 1.5).ceil()), reason: 'salt $salt, n $n: $quarters');
        }
      }
    }
  });
}
