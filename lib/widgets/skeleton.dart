import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';

/// A calm shimmer placeholder used while a stream loads (Section 6:
/// "Loading states are calm skeletons, not spinners where avoidable.").
class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    this.height = 16,
    this.width = double.infinity,
    this.radius = 8,
  });

  final double height;
  final double width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final base = context.semantic.muted.withValues(alpha: 0.16);
    final highlight = context.semantic.muted.withValues(alpha: 0.06);
    return Container(
          height: height,
          width: width,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(radius),
          ),
        )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(duration: 1200.ms, color: highlight);
  }
}
