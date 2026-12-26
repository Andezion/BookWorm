import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'theme_package.dart';

class EffectPainter extends CustomPainter {
  EffectPainter({required this.effect, required this.time, required this.density, this.fadeTop = 0}) : super(repaint: time);

  final ThemeEffect effect;
  final ValueListenable<double> time;
  final double density;
  final double fadeTop;

  Size? _cacheSize;
  Path? _cachePathA;
  Path? _cachePathB;
  List<TextPainter>? _notes;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    if (_cacheSize != size) {
      _cacheSize = size;
      _cachePathA = null;
      _cachePathB = null;
    }
    if (effect == ThemeEffect.none) return;
    if (fadeTop <= 0) {
      _paintEffect(canvas, size, t);
      return;
    }
    canvas.saveLayer(Offset.zero & size, Paint());
    _paintEffect(canvas, size, t);
    final strip = Rect.fromLTWH(0, 0, size.width, fadeTop);
    canvas.drawRect(
      strip,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(strip),
    );
    canvas.restore();
  }

  void _paintEffect(Canvas canvas, Size size, double t) {
    switch (effect) {
      case ThemeEffect.none:
        return;
      case ThemeEffect.candles:
        _candles(canvas, size, t);
      case ThemeEffect.serpent:
        _serpent(canvas, size, t);
      case ThemeEffect.moonFrost:
        _moonFrost(canvas, size, t);
      case ThemeEffect.blueFlame:
        _blueFlame(canvas, size, t);
      case ThemeEffect.phoenix:
        _phoenix(canvas, size, t);
      case ThemeEffect.potions:
        _potions(canvas, size, t);
      case ThemeEffect.relics:
        _relics(canvas, size, t);
      case ThemeEffect.footprints:
        _footprints(canvas, size, t);
    }
  }

  @override
  bool shouldRepaint(EffectPainter old) => old.effect != effect || old.density != density || old.time != time || old.fadeTop != fadeTop;

  static double _h(int i, int salt) {
    final v = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  @visibleForTesting
  static Offset spread(int i, int salt) {
    final jitter = 0.35 / math.sqrt(i + 4);
    final x = _h(1, salt) + i * 0.7548776662466927 + (_h(i, salt + 1000) - 0.5) * jitter;
    final y = _h(2, salt) + i * 0.5698402909980532 + (_h(i, salt + 2000) - 0.5) * jitter;
    return Offset(x - x.floorToDouble(), y - y.floorToDouble());
  }

  int _n(double base, Size s) {
    final area = (s.width * s.height / (390 * 844)).clamp(0.12, 2.5);
    return math.max(1, (base * area * density.clamp(0.3, 1)).round());
  }

  double _scale(Size s) => (s.shortestSide / 390).clamp(0.45, 1.6);

  static Color _a(Color c, double alpha) => c.withValues(alpha: alpha.clamp(0, 1).toDouble());

  void _glow(Canvas c, Offset o, double r, Color color, double alpha) {
    c.drawCircle(
      o,
      r,
      Paint()
        ..shader = RadialGradient(colors: [_a(color, alpha), _a(color, 0)]).createShader(Rect.fromCircle(center: o, radius: r)),
    );
  }

  static double _cycle(double t, double period, double offset) => ((t / period) + offset) % 1;

  void _candles(Canvas c, Size s, double t) {
    final k = _scale(s);
    final stars = _n(90, s);
    for (var i = 0; i < stars; i++) {
      final at = spread(i, 1);
      final o = Offset(at.dx * s.width, at.dy * s.height);
      final tw = 0.5 + 0.5 * math.sin(t * (0.6 + _h(i, 3) * 2.2) + i);
      final r = (0.4 + _h(i, 4) * 1.4) * k;
      final p = Paint()..color = _a(const Color(0xFFFFE9B0), (0.1 + 0.55 * tw) * (0.4 + _h(i, 5) * 0.6));
      c.drawCircle(o, r, p);
      if (r > 1.3 * k) {
        p.strokeWidth = 0.7;
        final l = r * 3.2 * tw;
        c.drawLine(o.translate(-l, 0), o.translate(l, 0), p);
        c.drawLine(o.translate(0, -l), o.translate(0, l), p);
      }
    }
    _glow(c, Offset(s.width * 0.5, s.height * 0.5), s.longestSide * 0.6, const Color(0xFFFFB347), 0.07);

    final n = _n(16, s);
    final candles = [
      for (var i = 0; i < n; i++) (i, 0.45 + _h(i, 11) * 0.75),
    ]..sort((a, b) => a.$2.compareTo(b.$2)); 
    for (final (i, depth) in candles) {
      final d = depth * k;
      final at = spread(i, 12);
      final x = (0.04 + at.dx * 0.92) * s.width + math.sin(t * 0.3 + i) * 6 * d;
      final y = (0.05 + at.dy * 0.88) * s.height + math.sin(t * (0.5 + _h(i, 14) * 0.4) + i * 1.7) * 10 * d;
      _candle(c, Offset(x, y), d, depth, t, i);
    }
  }

  void _candle(Canvas c, Offset top, double d, double depth, double t, int i) {
    final w = 7 * d;
    final h = 26 * d;
    final dim = 0.35 + depth * 0.55;
    final flicker = 1 + 0.13 * math.sin(t * 11 + i * 3) + 0.07 * math.sin(t * 17.3 + i);
    final flameH = 11 * d * flicker;
    final flameBase = top.translate(0, -1.5 * d);

    _glow(c, flameBase.translate(0, -flameH * 0.4), 30 * d * flicker, const Color(0xFFFFC45C), 0.3 * dim);

    final body = Rect.fromLTWH(top.dx - w / 2, top.dy, w, h);
    c.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(w * 0.25)),
      Paint()
        ..shader = LinearGradient(
          colors: [
            _a(const Color(0xFFCDB890), dim),
            _a(const Color(0xFFFFF6E0), dim),
            _a(const Color(0xFFBFA77C), dim),
          ],
        ).createShader(body),
    );
    c.drawCircle(top.translate(w * 0.32, h * 0.18), w * 0.18, Paint()..color = _a(const Color(0xFFFFF6E0), dim));
    c.drawLine(top, top.translate(0, -2 * d), Paint()
      ..color = _a(const Color(0xFF3A2A1A), dim)
      ..strokeWidth = 0.9 * d);

    final sway = math.sin(t * 5 + i) * 1.3 * d;
    final fw = 3.6 * d;
    final tip = flameBase.translate(sway, -flameH);
    final flame = Path()
      ..moveTo(tip.dx, tip.dy)
      ..quadraticBezierTo(flameBase.dx + fw, flameBase.dy - flameH * 0.3, flameBase.dx, flameBase.dy)
      ..quadraticBezierTo(flameBase.dx - fw, flameBase.dy - flameH * 0.3, tip.dx, tip.dy)
      ..close();
    final flameRect = Rect.fromPoints(tip.translate(-fw, 0), flameBase.translate(fw, 0));
    c.drawPath(
      flame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _a(const Color(0xFFFF7A1A), 0.0),
            _a(const Color(0xFFFFB238), 0.95 * dim + 0.05),
            _a(const Color(0xFFFFF7D6), dim + 0.05),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(flameRect),
    );
    c.drawCircle(flameBase.translate(0, -1.4 * d), 1.3 * d, Paint()..color = _a(const Color(0xFF8FB8FF), 0.45 * dim));
  }

  void _serpent(Canvas c, Size s, double t) {
    final k = _scale(s);
    for (var i = 0; i < 6; i++) {
      final span = s.width * 1.8;
      final x = ((t * (7 + i * 3) + _h(i, 1) * span) % span) - s.width * 0.4;
      final y = s.height * (0.12 + i * 0.15) + math.sin(t * 0.12 + i) * 18;
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: s.width * 0.9, height: 90 * k),
        Paint()
          ..color = _a(const Color(0xFF6FCF97), 0.045)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 36 * k),
      );
    }

    const period = 30.0;
    final travel = s.width * 1.9;
    final head = _cycle(t, period, 0.35) * travel - s.width * 0.45;
    final cy = s.height * 0.64;
    final amp = 38 * k;
    double yAt(double x) => cy + math.sin(x / (58 * k)) * amp + math.sin(x / (170 * k)) * amp * 0.6;

    const segments = 60;
    final spacing = 8.5 * k;
    final layer = Rect.fromLTWH(0, 0, s.width, s.height);
    c.saveLayer(layer, Paint()..color = Colors.white.withValues(alpha: 0.2));
    final body = Paint()..color = const Color(0xFF1F5A3E);
    final scale = Paint()
      ..color = const Color(0xFF7FD3A2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 * k;
    for (var j = segments; j >= 0; j--) {
      final x = head - j * spacing;
      final r = (14 * math.pow(1 - j / segments, 0.55) + 1.2) * k;
      final o = Offset(x, yAt(x));
      c.drawCircle(o, r, body);
      if (j.isEven && j > 2) c.drawArc(Rect.fromCircle(center: o, radius: r * 0.7), -math.pi * 0.9, math.pi * 0.8, false, scale);
    }
    final hp = Offset(head + 10 * k, yAt(head + 10 * k));
    final angle = math.atan2(yAt(head + 12 * k) - yAt(head + 8 * k), 4 * k);
    c.save();
    c.translate(hp.dx, hp.dy);
    c.rotate(angle);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: 38 * k, height: 26 * k), body);
    c.restore();
    c.restore();
    for (final side in [-1.0, 1.0]) {
      final eye = hp + Offset.fromDirection(angle + side * 0.9, 8 * k) + Offset.fromDirection(angle, 6 * k);
      _glow(c, eye, 10 * k, const Color(0xFFFFE066), 0.55);
      c.drawCircle(eye, 1.8 * k, Paint()..color = const Color(0xFFFFF3A0));
    }

    final drops = _n(6, s);
    for (var i = 0; i < drops; i++) {
      final p = 3.5 + _h(i, 21) * 3;
      final phaseT = t / p + _h(i, 22);
      final gen = phaseT.floor();
      final local = phaseT - gen;
      final at = spread(i + gen * drops, 23);
      final o = Offset(at.dx * s.width, at.dy * s.height);
      for (final lag in const [0.0, 0.22, 0.44]) {
        final rr = local - lag;
        if (rr <= 0) continue;
        c.drawOval(
          Rect.fromCenter(center: o, width: rr * 90 * k, height: rr * 30 * k),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = _a(const Color(0xFF9FE3B9), (1 - rr) * 0.28),
        );
      }
    }
  }

  void _moonFrost(Canvas c, Size s, double t) {
    final k = _scale(s);
    final moonR = (s.shortestSide * 0.13).clamp(18.0, 90.0);
    final moon = Offset(s.width * 0.76, s.height * 0.15);
    _glow(c, moon, moonR * 3.4, const Color(0xFFCFE3FF), 0.2 + 0.03 * math.sin(t * 0.5));
    final disk = Rect.fromCircle(center: moon, radius: moonR);
    c.drawCircle(
      moon,
      moonR,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFFFFFFFF), Color(0xFFDCE8F7), Color(0xFFAFC2DD)],
        ).createShader(disk),
    );
    final crater = Paint()..color = const Color(0xFF7E92B0).withValues(alpha: 0.22);
    for (var i = 0; i < 5; i++) {
      c.drawCircle(moon + Offset((_h(i, 31) - 0.5) * moonR * 1.2, (_h(i, 32) - 0.5) * moonR * 1.2), moonR * (0.08 + _h(i, 33) * 0.12), crater);
    }

    for (var i = 0; i < 5; i++) {
      final span = s.width + 500 * k;
      final x = ((_h(i, 41) * span + t * 10 * (0.5 + _h(i, 42))) % span) - 250 * k;
      final y = s.height * (0.06 + _h(i, 43) * 0.3);
      final cloud = Paint()
        ..color = _a(const Color(0xFF0E1830), 0.7)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * k);
      for (var j = 0; j < 4; j++) {
        c.drawOval(
          Rect.fromCenter(center: Offset(x + (j - 1.5) * 40 * k, y + math.sin(j * 2.1) * 8 * k), width: 90 * k, height: 34 * k),
          cloud,
        );
      }
    }

    final wraiths = math.max(2, _n(3, s));
    for (var i = 0; i < wraiths; i++) {
      final ph = _cycle(t, 26 + _h(i, 51) * 10, _h(i, 52));
      final y = s.height * 1.15 - ph * s.height * 1.4;
      final x = s.width * (0.1 + spread(i, 53).dx * 0.8) + math.sin(t * 0.4 + i * 2) * 30 * k;
      final alpha = math.sin(ph * math.pi) * 0.35;
      _wraith(c, Offset(x, y), (46 + _h(i, 54) * 30) * k, t + i, alpha);
    }

    _cachePathA ??= _frost(s, k);
    c.drawPath(
      _cachePathA!,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..strokeCap = StrokeCap.round
        ..color = _a(const Color(0xFFDDEBFF), 0.13 + 0.06 * math.sin(t * 0.7)),
    );

    final specks = _n(55, s);
    for (var i = 0; i < specks; i++) {
      final at = spread(i, 61);
      final y = ((at.dy * s.height) + t * (8 + _h(i, 62) * 20) * k) % s.height;
      final x = at.dx * s.width + math.sin(t * 0.8 + i) * 10 * k;
      c.drawCircle(Offset(x, y), (0.6 + _h(i, 64) * 1.4) * k, Paint()..color = _a(const Color(0xFFE6F0FF), 0.15 + _h(i, 65) * 0.35));
    }
  }

  void _wraith(Canvas c, Offset o, double size, double t, double alpha) {
    if (alpha <= 0.01) return;
    final w = size * 0.55;
    final path = Path()
      ..moveTo(o.dx, o.dy - size * 0.6)
      ..quadraticBezierTo(o.dx + w, o.dy - size * 0.55, o.dx + w * 0.9, o.dy + size * 0.2);
    
    const tatters = 7;
    for (var j = 0; j <= tatters; j++) {
      final fx = o.dx + w * 0.9 - (w * 1.8) * j / tatters;
      final fy = o.dy + size * (0.45 + (j.isEven ? 0.25 : 0.0)) + math.sin(t * 2.2 + j) * size * 0.06;
      path.lineTo(fx, fy);
    }
    path
      ..quadraticBezierTo(o.dx - w, o.dy - size * 0.55, o.dx, o.dy - size * 0.6)
      ..close();
    c.drawPath(
      path,
      Paint()
        ..color = _a(const Color(0xFF02040A), alpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.06),
    );
    c.drawOval(
      Rect.fromCenter(center: o.translate(0, -size * 0.32), width: w * 0.55, height: size * 0.28),
      Paint()..color = _a(Colors.black, alpha * 1.4),
    );
  }

  Path _frost(Size s, double k) {
    final path = Path();
    final rnd = math.Random(3);
    void branch(Offset from, double angle, double len, int depth) {
      if (depth == 0 || len < 3) return;
      final to = from + Offset.fromDirection(angle, len);
      path
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
      final spread = 0.5 + rnd.nextDouble() * 0.4;
      branch(to, angle - spread, len * 0.62, depth - 1);
      branch(to, angle + spread, len * 0.62, depth - 1);
      if (rnd.nextBool()) branch(to, angle, len * 0.7, depth - 1);
    }

    final corners = [
      (Offset.zero, math.pi / 4),
      (Offset(s.width, 0), math.pi * 3 / 4),
      (Offset(0, s.height), -math.pi / 4),
      (Offset(s.width, s.height), -math.pi * 3 / 4),
    ];
    for (final (o, base) in corners) {
      for (var i = 0; i < 4; i++) {
        branch(o, base + (rnd.nextDouble() - 0.5) * 1.3, (30 + rnd.nextDouble() * 40) * k, 5);
      }
    }
    return path;
  }

  void _blueFlame(Canvas c, Size s, double t) {
    final k = _scale(s);
    final base = Offset(s.width * 0.5, s.height * 1.02);
    _glow(c, base, s.width * 0.75, const Color(0xFF3FA9FF), 0.22 + 0.05 * math.sin(t * 2.3));

    final n = _n(80, s);
    final flame = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < n; i++) {
      final life = 2.0 + _h(i, 71) * 1.8;
      final age = _cycle(t, life, _h(i, 72));
      final spread = (_h(i, 73) - 0.5) * s.width * 0.5 * (1 - age * 0.7);
      final x = base.dx + spread + math.sin(t * 3 + i) * 10 * age * k;
      final y = base.dy - age * s.height * (0.32 + _h(i, 74) * 0.26);
      final r = (14 + _h(i, 75) * 20) * (1 - age) * k;
      final col = age < 0.25
          ? Color.lerp(const Color(0xFFFFFFFF), const Color(0xFF8FE3FF), age / 0.25)!
          : Color.lerp(const Color(0xFF8FE3FF), const Color(0xFF1E5BFF), (age - 0.25) / 0.75)!;
      flame.shader = RadialGradient(colors: [_a(col, (1 - age) * 0.28), _a(col, 0)])
          .createShader(Rect.fromCircle(center: Offset(x, y), radius: r + 1));
      c.drawCircle(Offset(x, y), r + 1, flame);
    }

    final sparks = _n(30, s);
    for (var i = 0; i < sparks; i++) {
      final life = 1.2 + _h(i, 81) * 1.4;
      final age = _cycle(t, life, _h(i, 82));
      final x = spread(i, 83).dx * s.width + math.sin(age * 6 + i) * 14 * k;
      final y = base.dy - age * s.height * (0.7 + _h(i, 84) * 0.35);
      c.drawCircle(Offset(x, y), 1.2 * k, Paint()..color = _a(const Color(0xFFDDF6FF), (1 - age) * 0.9));
    }

    final slips = _n(6, s);
    for (var i = 0; i < slips; i++) {
      final age = _cycle(t, 8 + _h(i, 91) * 4, _h(i, 92));
      final o = Offset(
        (0.1 + spread(i, 93).dx * 0.8) * s.width + math.sin(age * math.pi * 2 + i) * s.width * 0.08,
        base.dy - age * s.height,
      );
      final alpha = math.sin(age * math.pi) * 0.75;
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(math.sin(t * 1.3 + i) * 0.8);
      final rect = Rect.fromCenter(center: Offset.zero, width: 22 * k, height: 13 * k);
      c.drawRect(rect, Paint()..color = _a(const Color(0xFFF0E2C0), alpha));
      c.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * k
          ..color = _a(const Color(0xFF4A2E12), alpha * (0.4 + age * 0.6)),
      );
      final ink = Paint()
        ..color = _a(const Color(0xFF2D2A40), alpha * 0.7)
        ..strokeWidth = 0.9 * k;
      c.drawLine(Offset(-7 * k, -2 * k), Offset(7 * k, -2 * k), ink);
      c.drawLine(Offset(-7 * k, 2 * k), Offset(3 * k, 2 * k), ink);
      c.restore();
    }
  }

  void _phoenix(Canvas c, Size s, double t) {
    final k = _scale(s);
    final p = (t % 14) / 14;
    if (p < 0.3) {
      final intensity = math.sin(p / 0.3 * math.pi);
      _glow(c, Offset(s.width * 0.5, s.height * 1.05), s.longestSide * 0.8, const Color(0xFFFF6A1A), 0.32 * intensity);
    }

    final embers = _n(55, s);
    for (var i = 0; i < embers; i++) {
      final age = _cycle(t, 4 + _h(i, 101) * 4, _h(i, 102));
      final x = spread(i, 103).dx * s.width + math.sin(t * 1.5 + i) * 16 * k;
      final y = s.height * (1.02 - age * (0.8 + _h(i, 104) * 0.4));
      final flick = 0.6 + 0.4 * math.sin(t * 9 + i * 2);
      _glow(c, Offset(x, y), 5 * k, const Color(0xFFFF9A3C), (1 - age) * 0.6 * flick);
      c.drawCircle(Offset(x, y), 1.1 * k, Paint()..color = _a(const Color(0xFFFFE0A0), (1 - age) * flick));
    }

    final feathers = _n(12, s);
    for (var i = 0; i < feathers; i++) {
      final age = _cycle(t, 13 + _h(i, 111) * 9, _h(i, 112));
      final y = -60 * k + age * (s.height + 120 * k);
      final x = spread(i, 113).dx * s.width + math.sin(t * 0.7 + i * 1.3) * 42 * k;
      final rot = math.sin(t * 0.9 + i) * 0.7 + _h(i, 114) * math.pi * 2;
      final len = (28 + _h(i, 115) * 22) * k;
      _feather(c, Offset(x, y), len, rot, 0.55 + _h(i, 116) * 0.4);
    }
  }

  void _feather(Canvas c, Offset o, double len, double rot, double alpha) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(rot);
    final half = len / 2;
    final w = len * 0.22;
    final vane = Path()
      ..moveTo(0, -half)
      ..cubicTo(w * 1.3, -half * 0.4, w, half * 0.6, 0, half * 0.85)
      ..cubicTo(-w, half * 0.6, -w * 1.3, -half * 0.4, 0, -half)
      ..close();
    final rect = Rect.fromLTRB(-w, -half, w, half);
    _glow(c, Offset.zero, len * 0.8, const Color(0xFFFF7A2E), 0.18 * alpha);
    c.drawPath(
      vane,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_a(const Color(0xFFFFE08A), alpha), _a(const Color(0xFFFF8A2B), alpha), _a(const Color(0xFFB3201A), alpha)],
        ).createShader(rect),
    );
    final barb = Paint()
      ..color = _a(const Color(0xFF5A0D08), alpha * 0.5)
      ..strokeWidth = 0.7;
    for (var j = 1; j < 6; j++) {
      final y = -half + len * j / 7;
      c.drawLine(Offset(0, y), Offset(w * 0.8, y - len * 0.08), barb);
      c.drawLine(Offset(0, y), Offset(-w * 0.8, y - len * 0.08), barb);
    }
    c.drawLine(
      Offset(0, -half),
      Offset(0, half * 1.15),
      Paint()
        ..color = _a(const Color(0xFFFFF1C9), alpha)
        ..strokeWidth = 1.1,
    );
    c.restore();
  }

  static const _noteTexts = [
    'stir clockwise ×7',
    'crush, don’t cut',
    'add one more leaf',
    'better: a pinch less',
    'heat slowly!',
    'a counter-clockwise turn',
    'for enemies',
    'try it on the toad',
  ];

  void _potions(Canvas c, Size s, double t) {
    final k = _scale(s);
    for (var i = 0; i < 5; i++) {
      final age = _cycle(t, 16, i / 5);
      c.drawOval(
        Rect.fromCenter(
          center: Offset(s.width * (0.2 + i * 0.15) + math.sin(t * 0.3 + i) * 30, s.height * (1.05 - age * 0.55)),
          width: s.width * 0.55,
          height: 110 * k,
        ),
        Paint()
          ..color = _a(const Color(0xFF7BD389), 0.06 * math.sin(age * math.pi))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 40 * k),
      );
    }

    _notes ??= [
      for (final text in _noteTexts)
        TextPainter(
          text: TextSpan(text: text, style: _handwriting(18)),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final notes = _notes!;
    for (var i = 0; i < 6; i++) {
      const period = 18.0;
      final phaseT = t / period + i / 6;
      final gen = phaseT.floor();
      final local = phaseT - gen;
      final alpha = math.pow(math.sin(local * math.pi), 2) * 0.2;
      final tp = notes[(i + gen * 3) % notes.length];
      final at = spread(i + gen * 6, 121);
      final o = Offset(
        at.dx * (s.width - tp.width * k).clamp(1, double.infinity),
        at.dy * s.height * 0.95,
      );
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate((_h(i + gen, 123) - 0.5) * 0.25);
      c.scale(k);
      c.saveLayer(Rect.fromLTWH(-4, -4, tp.width + 8, tp.height + 8), Paint()..color = Colors.white.withValues(alpha: alpha));
      tp.paint(c, Offset.zero);
      if (_h(i + gen, 124) > 0.6) {
        c.drawLine(
          Offset(0, tp.height * 0.55),
          Offset(tp.width * local.clamp(0, 0.5) * 2, tp.height * 0.55),
          Paint()
            ..color = const Color(0xFFD8E8C0)
            ..strokeWidth = 1.2,
        );
      }
      c.restore();
      c.restore();
    }

    final bubbles = _n(42, s);
    for (var i = 0; i < bubbles; i++) {
      final life = 6 + _h(i, 131) * 6;
      final age = _cycle(t, life, _h(i, 132));
      final r = (3 + _h(i, 133) * 10) * k;
      final rise = s.height * (0.7 + _h(i, 134) * 0.35);
      final o = Offset(
        spread(i, 135).dx * s.width + math.sin(t * 2 + i) * 6 * (1 + age * 2) * k,
        s.height + r - age * rise,
      );
      final col = i.isEven ? const Color(0xFF8FE39A) : const Color(0xFFC59AF0);
      if (age > 0.94) {
        final pop = (age - 0.94) / 0.06;
        c.drawCircle(
          o,
          r * (1 + pop * 1.4),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = _a(col, (1 - pop) * 0.45),
        );
        continue;
      }
      final fade = math.min(1.0, age * 6);
      c.drawCircle(o, r, Paint()..color = _a(col, 0.08 * fade));
      c.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _a(col, 0.4 * fade),
      );
      c.drawCircle(o.translate(-r * 0.35, -r * 0.35), r * 0.22, Paint()..color = _a(Colors.white, 0.5 * fade));
    }
  }

  static TextStyle _handwriting(double size) {
    const base = TextStyle(color: Color(0xFFD8E8C0));
    try {
      return GoogleFonts.getFont('Caveat', textStyle: base, fontSize: size);
    } on Exception {
      return base.copyWith(fontSize: size, fontStyle: FontStyle.italic);
    }
  }


  void _relics(Canvas c, Size s, double t) {
    final k = _scale(s);
    for (var i = 0; i < 4; i++) {
      final span = s.width * 2;
      final x = ((t * (5 + i * 2) + _h(i, 141) * span) % span) - s.width * 0.5;
      c.drawOval(
        Rect.fromCenter(center: Offset(x, s.height * (0.62 + i * 0.06)), width: s.width, height: 80 * k),
        Paint()
          ..color = _a(const Color(0xFFB8C0D0), 0.05)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 30 * k),
      );
    }

    Offset wisp(double tt) => Offset(
      s.width * (0.5 + 0.36 * math.sin(tt * 0.13) + 0.06 * math.sin(tt * 0.47)),
      s.height * (0.42 + 0.18 * math.sin(tt * 0.21 + 1) + 0.04 * math.sin(tt * 0.9)),
    );
    for (var j = 26; j >= 1; j--) {
      final o = wisp(t - j * 0.09);
      final f = 1 - j / 27;
      c.drawCircle(o, (2 + 6 * f) * k, Paint()..color = _a(const Color(0xFFE8EEFF), 0.12 * f));
    }
    final head = wisp(t);
    _glow(c, head, 70 * k, const Color(0xFFDDE6FF), 0.22 + 0.06 * math.sin(t * 2));
    _glow(c, head, 18 * k, Colors.white, 0.8);
    for (var i = 0; i < 10; i++) {
      final age = _cycle(t, 2.5, i / 10);
      final from = wisp(t - age * 2.5);
      final o = from + Offset((_h(i, 151) - 0.5) * 40 * k * age, 30 * k * age);
      c.drawCircle(o, 1.3 * k, Paint()..color = _a(Colors.white, (1 - age) * 0.7));
    }

    final ash = _n(60, s);
    for (var i = 0; i < ash; i++) {
      final age = _cycle(t, 14 + _h(i, 161) * 10, _h(i, 162));
      final x = (spread(i, 163).dx * s.width + age * 80 * k + math.sin(t * 0.6 + i) * 12) % s.width;
      final y = s.height * (1.05 - age * 1.1);
      c.drawCircle(Offset(x, y), (0.7 + _h(i, 164) * 1.4) * k, Paint()..color = _a(const Color(0xFFA7ABB5), 0.35 * math.sin(age * math.pi)));
    }

    _cachePathA ??= _forest(s, k, 0.7, 0.18, 11);
    _cachePathB ??= _forest(s, k, 0.8, 0.26, 23);
    c.drawPath(_cachePathA!, Paint()..color = _a(const Color(0xFF1A1E2A), 0.75));
    c.drawPath(_cachePathB!, Paint()..color = _a(const Color(0xFF050608), 0.92));
  }

  Path _forest(Size s, double k, double horizon, double height, int seed) {
    final rnd = math.Random(seed);
    final path = Path()..moveTo(0, s.height);
    final baseY = s.height * (horizon + height * 0.6);
    path.lineTo(0, baseY);
    var x = 0.0;
    while (x < s.width + 40) {
      final w = (18 + rnd.nextDouble() * 26) * k;
      final h = s.height * height * (0.5 + rnd.nextDouble() * 0.6);
      final top = baseY - h;
      path.lineTo(x, baseY);
      for (var tier = 0; tier < 3; tier++) {
        final ty = top + h * tier * 0.28;
        final tw = w * (0.45 + tier * 0.28);
        path
          ..lineTo(x + w / 2 - tw / 2, ty + h * 0.34)
          ..lineTo(x + w / 2, ty);
        path.lineTo(x + w / 2 + tw / 2, ty + h * 0.34);
        path.lineTo(x + w / 2, ty + h * 0.12);
      }
      path.lineTo(x + w, baseY);
      x += w * (0.6 + rnd.nextDouble() * 0.5);
    }
    path
      ..lineTo(s.width, s.height)
      ..close();
    return path;
  }

  void _footprints(Canvas c, Size s, double t) {
    final k = _scale(s);
    const step = 0.55;
    const shown = 12;
    final walkers = math.max(2, _n(5, s));
    final paint = Paint();
    for (var w = 0; w < walkers; w++) {
      final fa = 0.05 + _h(w, 171) * 0.05;
      final fb = 0.04 + _h(w, 172) * 0.05;
      final pa = _h(w, 173) * 6.28;
      final pb = _h(w, 174) * 6.28;
      Offset at(double tt) => Offset(
        s.width * (0.5 + 0.44 * math.sin(tt * fa + pa)),
        s.height * (0.5 + 0.44 * math.sin(tt * fb + pb)),
      );
      final current = (t / step).floor();
      for (var j = 0; j < shown; j++) {
        final idx = current - j;
        final tt = idx * step;
        final o = at(tt);
        final dir = at(tt + 0.2) - o;
        final angle = dir.direction;
        final side = idx.isEven ? 1.0 : -1.0;
        final pos = o + Offset.fromDirection(angle + math.pi / 2, side * 5 * k);
        final fresh = j == 0 ? ((t / step) - current) : 1.0;
        paint.color = _a(const Color(0xFFFFE29A), (1 - j / shown) * 0.45 * fresh);
        c.save();
        c.translate(pos.dx, pos.dy);
        c.rotate(angle + math.pi / 2);
        c.drawOval(Rect.fromCenter(center: Offset(0, -3 * k), width: 6 * k, height: 9 * k), paint);
        c.drawOval(Rect.fromCenter(center: Offset(0, 5.5 * k), width: 4.6 * k, height: 5 * k), paint);
        c.restore();
      }
    }
  }
}
