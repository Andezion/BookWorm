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
        final painter = EffectPainter(effect: effect, time: time, density: 1);
        for (final t in const [0.0, 7.3, 61.7, 3600.0]) {
          time.value = t;
          final recorder = ui.PictureRecorder();
          painter.paint(Canvas(recorder), size);
          recorder.endRecording().dispose();
        }
      }
    });
  }
}
