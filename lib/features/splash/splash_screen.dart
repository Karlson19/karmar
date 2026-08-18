import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../../widgets/curtain/curtain_painter.dart';

/// The opening moment: a real pair of curtains, drawn shut, parts to reveal
/// the KARMAR wordmark and its motto standing in warm daylight — then the
/// whole scene dissolves into the app.
///
/// The wordmark sits *between* the room and the curtains, so the letters are
/// physically uncovered as the fabric travels, not faded in on top.
///
/// Tap anywhere to skip. With reduced motion enabled the scene appears already
/// open and simply holds for a beat.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.next});

  /// What the splash resolves into (the auth gate, or the setup screen).
  final Widget next;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  );

  bool _showApp = false;
  bool _initialised = false;
  bool _reducedMotion = false;

  // The choreography, as intervals over the one controller.
  late final Animation<double> _open = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.16, 0.62, curve: Curves.easeInOutCubic),
  );
  late final Animation<double> _brand = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.26, 0.52, curve: Curves.easeOut),
  );
  late final Animation<double> _motto = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.52, 0.80, curve: Curves.easeOut),
  );

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _showApp = true);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    _reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reducedMotion) {
      _c.value = 1.0;
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) setState(() => _showApp = true);
      });
    } else {
      _c.forward();
    }
  }

  void _skip() {
    if (_showApp || _c.isCompleted) return;
    _c.animateTo(
      1.0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedSwitcher(
      duration: _reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 450),
      child: _showApp
          ? widget.next
          : GestureDetector(
              key: const ValueKey('splash'),
              onTap: _skip,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final sway = _reducedMotion
                      ? 0.0
                      : _c.value * 2 * math.pi * 1.2;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // The lit room.
                      CustomPaint(
                        painter: CurtainPainter(
                          open: _open.value,
                          sway: sway,
                          isDark: isDark,
                          paintCurtains: false,
                        ),
                      ),
                      // The wordmark, standing in the light.
                      _Wordmark(brand: _brand.value, motto: _motto.value),
                      // The curtains, travelling open in front of it.
                      CustomPaint(
                        painter: CurtainPainter(
                          open: _open.value,
                          sway: sway,
                          isDark: isDark,
                          paintRoom: false,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.brand, required this.motto});

  /// 0..1 reveal progress for the brand name / the motto line.
  final double brand;
  final double motto;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Opacity(
            opacity: brand,
            child: Transform.scale(
              scale: 0.94 + 0.06 * brand,
              child: Text(
                'KARMAR',
                style: GoogleFonts.fraunces(
                  fontSize: 46,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 8,
                  color: AppColors.dusk,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Opacity(
            opacity: motto,
            child: Transform.translate(
              offset: Offset(0, 10 * (1 - motto)),
              child: Text(
                'What goes around comes around.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontStyle: FontStyle.italic,
                  letterSpacing: 0.4,
                  color: AppColors.dusk.withValues(alpha: 0.75),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
