import 'package:flutter/material.dart';

import '../../../models/control_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';

/// A quiet chip telling the user what last moved the curtain (v2 spec 3.5), so
/// nobody is left wondering why it moved. Hidden until a source is known.
class MovedByChip extends StatelessWidget {
  const MovedByChip({super.key, required this.source});

  final CommandSource source;

  @override
  Widget build(BuildContext context) {
    if (!source.isKnown) return const SizedBox.shrink();
    final muted = context.semantic.muted;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: muted.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(source.icon, size: 15, color: AppColors.sun),
            const SizedBox(width: 7),
            Text(
              source.label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
