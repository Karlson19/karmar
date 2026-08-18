import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Paints a living sky behind the weather card: a gradient that follows the
/// time of day, a sun or moon that tracks its real arc, drifting clouds, and
/// rain when the forecast calls for it.
///
/// Deliberately built from the Daylight palette's warmth rather than a new
/// accent — it should read as the same app, just breathing.
class SkyPainter extends CustomPainter {
  SkyPainter({
    required this.t,
    required this.dayFraction,
    required this.cloudiness,
    required this.rain,
    required this.isDark,
  });

  /// Continuous animation phase in radians.
  final double t;

  /// 0..1 through the day: 0 = midnight, 0.5 = noon.
  final double dayFraction;

  /// 0 = clear, 1 = overcast.
  final double cloudiness;

  /// 0 = dry, 1 = heavy rain.
  final double rain;

  final bool isDark;

  bool get _isNight => dayFraction < 0.25 || dayFraction > 0.78;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    _paintSkyGradient(canvas, rect);
    _paintCelestialBody(canvas, size);
    _paintClouds(canvas, size);
    if (rain > 0.02) _paintRain(canvas, size);
  }

  /// The sky itself, shifting from dawn through noon to dusk and night.
  void _paintSkyGradient(Canvas canvas, Rect rect) {
    final (top, bottom) = _skyColors();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );
  }

  (Color, Color) _skyColors() {
    // Keyframes around the day, blended by how far through we are.
    const night = (Color(0xFF141B2B), Color(0xFF232B3B));
    const dawn = (Color(0xFF3B4260), Color(0xFFE8A06A));
    const day = (Color(0xFF7FB2D9), Color(0xFFCFE4F2));
    const dusk = (Color(0xFF4A4468), Color(0xFFF2A65A));

    (Color, Color) blend((Color, Color) a, (Color, Color) b, double k) =>
        (Color.lerp(a.$1, b.$1, k)!, Color.lerp(a.$2, b.$2, k)!);

    (Color, Color) base;
    if (dayFraction < 0.2) {
      base = night;
    } else if (dayFraction < 0.32) {
      base = blend(night, dawn, (dayFraction - 0.2) / 0.12);
    } else if (dayFraction < 0.45) {
      base = blend(dawn, day, (dayFraction - 0.32) / 0.13);
    } else if (dayFraction < 0.68) {
      base = day;
    } else if (dayFraction < 0.8) {
      base = blend(day, dusk, (dayFraction - 0.68) / 0.12);
    } else if (dayFraction < 0.88) {
      base = blend(dusk, night, (dayFraction - 0.8) / 0.08);
    } else {
      base = night;
    }

    // Overcast drains the colour out of the sky.
    const grey = Color(0xFF6B7280);
    const greyDark = Color(0xFF3A4250);
    final flat = isDark ? greyDark : grey;
    return (
      Color.lerp(base.$1, flat, cloudiness * 0.55)!,
      Color.lerp(base.$2, flat, cloudiness * 0.4)!,
    );
  }

  /// Sun by day, moon by night, following a real arc across the card.
  void _paintCelestialBody(Canvas canvas, Size size) {
    // Map 06:00–18:00 onto the visible arc.
    final arc = ((dayFraction - 0.25) / 0.53).clamp(-0.2, 1.2);
    final x = size.width * (0.12 + arc * 0.76);
    final y = size.height * (0.72 - math.sin(arc * math.pi) * 0.5);
    final center = Offset(x, y);

    final visible = (1 - cloudiness * 0.75).clamp(0.15, 1.0);
    final r = size.height * 0.13;

    if (_isNight) {
      // Moon: a soft disc with a bite taken out for the crescent.
      final glow = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFE8EEF7).withValues(alpha: 0.5 * visible),
            const Color(0xFFE8EEF7).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 3));
      canvas.drawCircle(center, r * 3, glow);
      canvas.saveLayer(null, Paint());
      canvas.drawCircle(
        center,
        r,
        Paint()..color = const Color(0xFFEEF3FA).withValues(alpha: visible),
      );
      canvas.drawCircle(
        center.translate(r * 0.55, -r * 0.35),
        r * 0.92,
        Paint()..blendMode = BlendMode.clear,
      );
      canvas.restore();
      return;
    }

    // Sun: warm core with a breathing corona.
    final pulse = 1 + 0.04 * math.sin(t);
    canvas.drawCircle(
      center,
      r * 3.4 * pulse,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE7B8).withValues(alpha: 0.55 * visible),
            const Color(0xFFFFE7B8).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 3.4)),
    );
    canvas.drawCircle(
      center,
      r * pulse,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF6E0).withValues(alpha: visible),
            const Color(0xFFF2A65A).withValues(alpha: visible),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
  }

  /// Layered clouds drifting at different speeds for a sense of depth.
  void _paintClouds(Canvas canvas, Size size) {
    if (cloudiness < 0.05) return;
    final layers = [
      (speed: 0.010, y: 0.30, scale: 1.00, alpha: 0.85),
      (speed: 0.017, y: 0.50, scale: 0.72, alpha: 0.62),
      (speed: 0.007, y: 0.20, scale: 1.25, alpha: 0.45),
    ];

    for (final layer in layers) {
      final paint = Paint()
        ..color = (isDark ? const Color(0xFF9AA6B8) : Colors.white).withValues(
          alpha: layer.alpha * cloudiness,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

      // Two copies so the drift wraps seamlessly.
      final span = size.width * 1.6;
      final offset = (t * layer.speed * size.width) % span;
      for (final copy in [0.0, -span]) {
        _cloud(
          canvas,
          Offset(offset + copy, size.height * layer.y),
          size.height * 0.16 * layer.scale,
          paint,
        );
        _cloud(
          canvas,
          Offset(offset + copy + span * 0.55, size.height * (layer.y + 0.08)),
          size.height * 0.12 * layer.scale,
          paint,
        );
      }
    }
  }

  void _cloud(Canvas canvas, Offset at, double r, Paint paint) {
    canvas.drawCircle(at, r, paint);
    canvas.drawCircle(at.translate(r * 0.85, r * 0.15), r * 0.78, paint);
    canvas.drawCircle(at.translate(-r * 0.85, r * 0.2), r * 0.66, paint);
    canvas.drawCircle(at.translate(r * 0.1, -r * 0.5), r * 0.7, paint);
  }

  /// Falling streaks, seeded so they look scattered but animate smoothly.
  void _paintRain(Canvas canvas, Size size) {
    final count = (rain * 46).round();
    final paint = Paint()
      ..color = const Color(0xFFBFD4E8).withValues(alpha: 0.5 * rain)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final seed = i * 97.13;
      final x = (seed % size.width);
      final fall = ((t * 90) + seed * 3) % (size.height + 40);
      final y = fall - 20;
      canvas.drawLine(Offset(x, y), Offset(x - 3, y + 12), paint);
    }
  }

  @override
  bool shouldRepaint(covariant SkyPainter old) =>
      old.t != t ||
      old.dayFraction != dayFraction ||
      old.cloudiness != cloudiness ||
      old.rain != rain ||
      old.isDark != isDark;
}
