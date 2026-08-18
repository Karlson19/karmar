import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';

/// A Siri-style listening orb: a soft, glowing, fluidly morphing amber blob
/// that swells with the voice. Calm and organic, not a bouncing waveform
/// (v2 spec 5). Stays on-brand — amber only, no second accent.
class SiriOrb extends StatefulWidget {
  const SiriOrb({super.key, this.level = 0, this.active = true});

  /// 0..1 microphone loudness; drives the swell and brightness.
  final double level;

  /// When false the orb rests quietly (used while thinking / initialising).
  final bool active;

  @override
  State<SiriOrb> createState() => _SiriOrbState();
}

class _SiriOrbState extends State<SiriOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  // Smooth the raw level so the orb glides rather than jitters.
  double _smooth = 0;

  @override
  void didUpdateWidget(covariant SiriOrb old) {
    super.didUpdateWidget(old);
    _smooth = _smooth + (widget.level.clamp(0, 1) - _smooth) * 0.35;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 150,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          return CustomPaint(
            painter: _OrbPainter(
              t: _c.value * 2 * math.pi,
              level: widget.active ? _smooth : 0,
            ),
          );
        },
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({required this.t, required this.level});

  final double t;
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final base = size.width * 0.30;
    final swell = base * (1 + 0.14 * math.sin(t) + 0.34 * level);

    // Outer glow.
    canvas.drawCircle(
      center,
      swell * 1.9,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.sun.withValues(alpha: 0.28 + 0.25 * level),
            AppColors.sun.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: swell * 1.9))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    // Three morphing lobes at different phases give the fluid Siri motion.
    _blob(canvas, center, swell, phase: 0, hue: const Color(0xFFF2A65A));
    _blob(
      canvas,
      center + Offset(swell * 0.10, -swell * 0.08),
      swell * 0.9,
      phase: 2.1,
      hue: const Color(0xFFFAC98A),
    );
    _blob(
      canvas,
      center + Offset(-swell * 0.08, swell * 0.06),
      swell * 0.82,
      phase: 4.2,
      hue: const Color(0xFFF08A3C),
    );

    // Bright warm core highlight.
    canvas.drawCircle(
      center + Offset(-swell * 0.12, -swell * 0.14),
      swell * 0.5,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFFFFF3DC).withValues(alpha: 0.9),
                const Color(0xFFFFF3DC).withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: center + Offset(-swell * 0.12, -swell * 0.14),
                radius: swell * 0.5,
              ),
            ),
    );
  }

  void _blob(
    Canvas canvas,
    Offset center,
    double r, {
    required double phase,
    required Color hue,
  }) {
    final path = Path();
    const points = 48;
    for (var i = 0; i <= points; i++) {
      final a = (i / points) * 2 * math.pi;
      final wobble =
          1 +
          0.06 * math.sin(3 * a + t + phase) +
          0.045 * math.sin(5 * a - 1.3 * t + phase) +
          0.05 * level * math.sin(2 * a + 0.7 * t);
      final rr = r * wobble;
      final p = center + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [hue, hue.withValues(alpha: 0.75)],
        ).createShader(Rect.fromCircle(center: center, radius: r))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  @override
  bool shouldRepaint(covariant _OrbPainter old) =>
      old.t != t || old.level != level;
}
