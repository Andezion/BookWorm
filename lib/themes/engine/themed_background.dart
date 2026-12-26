import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:flutter/scheduler.dart';

import 'theme_effects.dart';
import 'theme_package.dart';

abstract final class AmbientEffects {
  static final suspended = ValueNotifier<int>(0);
}

class SuspendAmbientEffects extends StatefulWidget {
  const SuspendAmbientEffects({super.key, required this.child});

  final Widget child;

  @override
  State<SuspendAmbientEffects> createState() => _SuspendAmbientEffectsState();
}

class _SuspendAmbientEffectsState extends State<SuspendAmbientEffects> {
  @override
  void initState() {
    super.initState();
    AmbientEffects.suspended.value++;
  }

  @override
  void dispose() {
    AmbientEffects.suspended.value--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}


class ThemedBackground extends StatelessWidget {
  const ThemedBackground({super.key, required this.theme, required this.child, this.showEffect = false});

  final ThemePackage theme;
  final Widget child;
  final bool showEffect;

  @override
  Widget build(BuildContext context) => _BackdropScope(
    theme: theme,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: theme.gradient),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (theme.pattern != ThemePattern.none)
            RepaintBoundary(
              child: CustomPaint(
                painter: PatternPainter(theme.pattern, theme.patternColor ?? theme.primary),
              ),
            ),
          if (showEffect) AmbientEffectLayer(theme: theme),
          child,
        ],
      ),
    ),
  );
}

class _BackdropScope extends InheritedWidget {
  const _BackdropScope({required this.theme, required super.child});

  final ThemePackage theme;

  static ThemePackage? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_BackdropScope>()?.theme;

  @override
  bool updateShouldNotify(_BackdropScope oldWidget) => oldWidget.theme != theme;
}

class AmbientScaffold extends StatelessWidget {
  const AmbientScaffold({super.key, this.appBar, required this.body, this.floatingActionButton});

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final theme = _BackdropScope.of(context);
    return Scaffold(
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (theme != null) AmbientEffectLayer(theme: theme, fadeTop: 24),
          body,
        ],
      ),
    );
  }
}

class AmbientEffectLayer extends StatefulWidget {
  const AmbientEffectLayer({super.key, required this.theme, this.fadeTop = 0});

  final ThemePackage theme;

  final double fadeTop;

  @override
  State<AmbientEffectLayer> createState() => _AmbientEffectLayerState();
}

class _AmbientEffectLayerState extends State<AmbientEffectLayer> with SingleTickerProviderStateMixin {
  static const _stillTime = 7.3;

  final _time = ValueNotifier<double>(_stillTime);
  Ticker? _ticker;
  double _offset = _stillTime;
  double _speed = 1;
  MotionLevel _level = MotionLevel.full;
  Size? _restingSize;

  @override
  void initState() {
    super.initState();
    AmbientEffects.suspended.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _level = MotionScope.of(context);
    _sync();
  }

  @override
  void didUpdateWidget(AmbientEffectLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final run = widget.theme.effect != ThemeEffect.none && _level != MotionLevel.off && AmbientEffects.suspended.value == 0;
    final running = _ticker?.isActive ?? false;
    if (running && (!run || _speed != _level.speed)) {
      _ticker!.stop();
      _offset = _time.value;
    }
    _speed = _level.speed;
    if (run && !(_ticker?.isActive ?? false)) {
      _ticker ??= createTicker(_tick);
      _offset = _time.value;
      _ticker!.start();
    }
  }

  void _tick(Duration elapsed) => _time.value = _offset + elapsed.inMicroseconds / 1e6 * _speed;

  @override
  void dispose() {
    AmbientEffects.suspended.removeListener(_sync);
    _ticker?.dispose();
    _time.dispose();
    super.dispose();
  }

  Size _layoutSize(BuildContext context, Size available) {
    final resting = _restingSize;
    final keyboardOpen = View.of(context).viewInsets.bottom > 0;
    if (keyboardOpen && resting != null && resting.width == available.width && resting.height > available.height) return resting;
    return _restingSize = available;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    if (theme.effect == ThemeEffect.none) return const SizedBox.shrink();
    return IgnorePointer(
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = _layoutSize(context, constraints.biggest);
            return OverflowBox(
              alignment: Alignment.topCenter,
              minWidth: size.width,
              maxWidth: size.width,
              minHeight: size.height,
              maxHeight: size.height,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  isComplex: true,
                  willChange: _level != MotionLevel.off,
                  painter: EffectPainter(
                    effect: theme.effect,
                    time: _time,
                    density: _level == MotionLevel.off ? MotionLevel.calm.density : _level.density,
                    fadeTop: widget.fadeTop,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class PatternPainter extends CustomPainter {
  PatternPainter(this.pattern, this.color);

  final ThemePattern pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(pattern.index * 7919 + 17);
    switch (pattern) {
      case ThemePattern.none:
        return;
      case ThemePattern.paper:
        final paint = Paint()..color = color.withValues(alpha: 0.035);
        for (var i = 0; i < 260; i++) {
          canvas.drawCircle(
            Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
            rnd.nextDouble() * 2.2 + 0.4,
            paint,
          );
        }
      case ThemePattern.stars:
        for (var i = 0; i < 110; i++) {
          final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
          final r = rnd.nextDouble() * 1.6 + 0.3;
          final paint = Paint()..color = color.withValues(alpha: 0.15 + rnd.nextDouble() * 0.45);
          canvas.drawCircle(o, r, paint);
          if (r > 1.5) _sparkle(canvas, o, r * 4, paint..strokeWidth = 0.8);
        }
      case ThemePattern.dunes:
        for (var layer = 0; layer < 5; layer++) {
          final y0 = size.height * (0.45 + layer * 0.12);
          final path = Path()..moveTo(0, y0);
          for (double x = 0; x <= size.width; x += 8) {
            path.lineTo(x, y0 + math.sin(x / (60 + layer * 25) + layer) * (14 + layer * 4));
          }
          path
            ..lineTo(size.width, size.height)
            ..lineTo(0, size.height)
            ..close();
          canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.05 + layer * 0.015));
        }
      case ThemePattern.grid:
        final paint = Paint()
          ..color = color.withValues(alpha: 0.04)
          ..strokeWidth = 1;
        for (double x = 0; x < size.width; x += 28) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        for (double y = 0; y < size.height; y += 28) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case ThemePattern.leaves:
        for (var i = 0; i < 28; i++) {
          final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
          canvas.save();
          canvas.translate(o.dx, o.dy);
          canvas.rotate(rnd.nextDouble() * math.pi * 2);
          final s = 10 + rnd.nextDouble() * 16;
          final leaf = Path()
            ..moveTo(0, -s)
            ..quadraticBezierTo(s * 0.6, 0, 0, s)
            ..quadraticBezierTo(-s * 0.6, 0, 0, -s);
          canvas.drawPath(leaf, Paint()..color = color.withValues(alpha: 0.06));
          canvas.restore();
        }
      case ThemePattern.embers:
        for (var i = 0; i < 70; i++) {
          final o = Offset(rnd.nextDouble() * size.width, size.height * (0.3 + rnd.nextDouble() * 0.7));
          canvas.drawCircle(
            o,
            rnd.nextDouble() * 2.5 + 0.5,
            Paint()
              ..color = color.withValues(alpha: 0.1 + rnd.nextDouble() * 0.35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
          );
        }
      case ThemePattern.runes:
        const runes = 'ᚠᚢᚦᚨᚱᚲᚷᚹᚺᚾᛁᛃᛇᛈᛉᛊᛏᛒᛖᛗᛚᛜᛞᛟ';
        for (var i = 0; i < 40; i++) {
          final tp = TextPainter(
            text: TextSpan(
              text: runes[rnd.nextInt(runes.length)],
              style: TextStyle(color: color.withValues(alpha: 0.07), fontSize: 18 + rnd.nextDouble() * 22),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height));
        }
      case ThemePattern.crests:
        final paint = Paint()
          ..color = color.withValues(alpha: 0.06)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        for (double y = 40; y < size.height; y += 120) {
          for (double x = (y ~/ 120).isEven ? 40 : 100; x < size.width; x += 120) {
            _shield(canvas, Offset(x, y), 22, paint);
          }
        }
    }
  }

  void _sparkle(Canvas c, Offset o, double r, Paint p) {
    c.drawLine(o.translate(-r, 0), o.translate(r, 0), p);
    c.drawLine(o.translate(0, -r), o.translate(0, r), p);
  }

  void _shield(Canvas c, Offset o, double s, Paint p) {
    final path = Path()
      ..moveTo(o.dx - s, o.dy - s)
      ..lineTo(o.dx + s, o.dy - s)
      ..lineTo(o.dx + s, o.dy)
      ..quadraticBezierTo(o.dx + s, o.dy + s, o.dx, o.dy + s * 1.4)
      ..quadraticBezierTo(o.dx - s, o.dy + s, o.dx - s, o.dy)
      ..close();
    c.drawPath(path, p);
    c.drawCircle(o.translate(0, -s * 0.1), s * 0.35, p);
  }

  @override
  bool shouldRepaint(PatternPainter old) => old.pattern != pattern || old.color != color;
}
