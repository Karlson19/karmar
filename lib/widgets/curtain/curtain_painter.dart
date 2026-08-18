import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Paints a realistic pair of fabric curtains over a warm room.
///
/// Two panels hang from a rod. As [open] rises 0 → 1 they gather toward the
/// edges: the panels narrow and their folds compress, exactly like real fabric
/// bunching up. Each fold is shaded as a soft cylinder, the leading edges
/// ripple with a gentle sine wave, and [sway] (radians, continuous) drifts the
/// fabric while the curtain is in motion.
///
/// [paintRoom] / [paintCurtains] let callers split the layers — the splash
/// screen paints the room, lays text on top, then paints the curtains above it
/// so the wordmark is physically revealed as the panels part.
class CurtainPainter extends CustomPainter {
  CurtainPainter({
    required this.open,
    required this.sway,
    required this.isDark,
    this.paintRoom = true,
    this.paintCurtains = true,
    this.foldsPerPanel = 6,
  });

  /// 0 = drawn shut, 1 = fully gathered open.
  final double open;

  /// Continuous phase in radians for fabric drift.
  final double sway;

  final bool isDark;
  final bool paintRoom;
  final bool paintCurtains;
  final int foldsPerPanel;

  // ---- palette -------------------------------------------------------------

  Color get _fabricLight => isDark ? AppColors.duskSurfaceHigh : Colors.white;
  Color get _fabricShadow =>
      isDark ? AppColors.shadeDark : const Color(0xFFD3CBBA);

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void paint(Canvas canvas, Size size) {
    if (paintRoom) _paintRoomLayer(canvas, size);
    if (paintCurtains) {
      final gathered = Curves.easeInOut.transform(open.clamp(0.0, 1.0));
      // Panels overlap slightly at centre when shut so no light leaks through.
      final panelW = _lerp(size.width * 0.52, size.width * 0.135, gathered);
      _paintPanel(canvas, size, panelW, left: true);
      _paintPanel(canvas, size, panelW, left: false);
      _paintRod(canvas, size);
    }
  }

  // ---- the room behind ------------------------------------------------------

  void _paintRoomLayer(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // The daylight outside is always bright — the fabric is what hides it.
    // Even a sliver of gap shows true warm sun, like a real window.
    const warmTop = Color(0xFFFFE9C4);
    const warmMid = Color(0xFFFAC98A);
    const warmBottom = AppColors.sun;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [warmTop, warmMid, warmBottom],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    // The sun itself, blooming a little wider as the curtains part.
    final center = Offset(size.width * 0.5, size.height * 0.34);
    final radius = size.width * (0.38 + 0.30 * open);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFFBEF).withValues(alpha: 0.95),
            const Color(0xFFFFF6E3).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  // ---- one curtain panel -----------------------------------------------------

  void _paintPanel(
    Canvas canvas,
    Size size,
    double panelW, {
    required bool left,
  }) {
    final h = size.height;
    final w = size.width;
    // Ripple amplitude on the leading edge; kept below the centre overlap so
    // a shut curtain never leaks light.
    final amp = math.min(panelW * 0.10, w * 0.016);

    // Wavy leading-edge path for this panel.
    final edge = _edgePoints(size, panelW, amp, left);
    final clip = Path()..moveTo(left ? 0 : w, 0);
    clip.lineTo(edge.first.dx, edge.first.dy);
    for (final p in edge.skip(1)) {
      clip.lineTo(p.dx, p.dy);
    }
    clip.lineTo(left ? 0 : w, h);
    clip.close();

    canvas.save();
    canvas.clipPath(clip);

    // Pleated folds: soft cylinders whose highlight drifts with the sway.
    final foldW = panelW / foldsPerPanel;
    for (var i = 0; i < foldsPerPanel; i++) {
      final isLast = i == foldsPerPanel - 1;
      final width = isLast ? foldW + amp * 2 : foldW;
      final start = i * foldW;
      final x = left ? start : w - start - width;
      final rect = Rect.fromLTWH(x, 0, width, h);

      final hp = (0.5 + 0.12 * math.sin(sway * 0.8 + i * 1.35)).clamp(
        0.15,
        0.85,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [_fabricShadow, _fabricLight, _fabricShadow],
            stops: [0.02, hp.toDouble(), 0.98],
          ).createShader(rect),
      );
    }

    // Depth: the fabric darkens slightly toward the leading edge...
    final edgeShade = Rect.fromLTWH(
      left ? panelW - foldW * 1.4 : w - panelW,
      0,
      foldW * 1.4 + amp,
      h,
    );
    canvas.drawRect(
      edgeShade,
      Paint()
        ..shader = LinearGradient(
          begin: left ? Alignment.centerLeft : Alignment.centerRight,
          end: left ? Alignment.centerRight : Alignment.centerLeft,
          colors: [
            _fabricShadow.withValues(alpha: 0),
            _fabricShadow.withValues(alpha: 0.45),
          ],
        ).createShader(edgeShade),
    );

    // ...and toward the hem at the bottom.
    final hem = Rect.fromLTWH(
      left ? 0 : w - panelW - amp,
      h * 0.9,
      panelW + amp,
      h * 0.1,
    );
    canvas.drawRect(
      hem,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _fabricShadow.withValues(alpha: 0),
            _fabricShadow.withValues(alpha: isDark ? 0.6 : 0.35),
          ],
        ).createShader(hem),
    );

    canvas.restore();

    // Crisp leading-edge line so the fabric reads against the light.
    final stroke = Path()..moveTo(edge.first.dx, edge.first.dy);
    for (final p in edge.skip(1)) {
      stroke.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      stroke,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _fabricShadow.withValues(alpha: 0.7),
    );
  }

  /// The rippling inner edge of a panel, top to bottom.
  List<Offset> _edgePoints(Size size, double panelW, double amp, bool left) {
    const steps = 26;
    final baseX = left ? panelW : size.width - panelW;
    return [
      for (var i = 0; i <= steps; i++)
        Offset(
          baseX +
              (left ? 1 : -1) *
                  amp *
                  math.sin(sway + (i / steps) * math.pi * 3) *
                  // pinned at the rod, freest at the hem
                  _lerp(0.15, 1.0, i / steps),
          size.height * (i / steps),
        ),
    ];
  }

  // ---- the rod ---------------------------------------------------------------

  void _paintRod(Canvas canvas, Size size) {
    final rodH = size.height * 0.028;
    final rod = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, rodH),
      Radius.circular(rodH / 2),
    );
    canvas.drawRRect(
      rod,
      Paint()
        ..color = isDark ? const Color(0xFF0F141E) : const Color(0xFFC6BCA6),
    );
    // Soft shadow the rod casts on the fabric below.
    final under = Rect.fromLTWH(0, rodH, size.width, rodH * 1.6);
    canvas.drawRect(
      under,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: isDark ? 0.35 : 0.18),
            Colors.black.withValues(alpha: 0),
          ],
        ).createShader(under),
    );
  }

  @override
  bool shouldRepaint(covariant CurtainPainter old) =>
      old.open != open ||
      old.sway != sway ||
      old.isDark != isDark ||
      old.paintRoom != paintRoom ||
      old.paintCurtains != paintCurtains;
}
