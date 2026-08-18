import 'package:flutter/material.dart';

import '../../../widgets/curtain/curtain_painter.dart';

/// The signature "light curtain" on Home (Section 6): a real pair of fabric
/// curtains that gather toward the edges as `position/current` rises, parting
/// to reveal warm amber daylight.
///
///  - Value changes glide with an eased tween.
///  - While [moving] the fabric sways gently, like a curtain actually
///    travelling on its rod.
///  - Reduced motion: values snap and the fabric hangs still.
class LightCurtain extends StatefulWidget {
  const LightCurtain({super.key, required this.open, required this.moving});

  /// 0..100 percent open.
  final double open;
  final bool moving;

  @override
  State<LightCurtain> createState() => _LightCurtainState();
}

class _LightCurtainState extends State<LightCurtain>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sway = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void didUpdateWidget(covariant LightCurtain oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moving != widget.moving) _syncSway();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSway();
  }

  void _syncSway() {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.moving && !reducedMotion) {
      _sway.repeat();
    } else {
      _sway
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fraction = (widget.open.clamp(0, 100)) / 100.0;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: fraction, end: fraction),
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeInOutCubic,
      builder: (context, animatedOpen, _) {
        return AnimatedBuilder(
          animation: _sway,
          builder: (context, _) {
            return AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: CustomPaint(
                  painter: CurtainPainter(
                    open: animatedOpen,
                    sway: _sway.value * 2 * 3.14159265,
                    isDark: isDark,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
