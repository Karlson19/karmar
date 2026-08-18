import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../wake_word_controller.dart';

/// A quiet line on Home showing that hands-free listening is on, what it just
/// heard, and what it did. Always showing the transcript keeps the feature
/// honest — during a demo the examiner can see it really understood.
class WakeWordBanner extends ConsumerWidget {
  const WakeWordBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wake = ref.watch(wakeWordProvider);
    if (!wake.isOn) return const SizedBox.shrink();

    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;
    final armed = wake.status == WakeStatus.armed;
    final working = wake.status == WakeStatus.working;

    final (label, detail) = switch (wake.status) {
      WakeStatus.armed => ('Yes?', 'Say what you\'d like'),
      WakeStatus.working => ('One moment…', wake.heard),
      _ => (
        'Listening for "KARMAR"',
        wake.lastResult != null
            ? 'Last: "${wake.lastResult!.transcript}" → '
                  '${wake.lastResult!.command.humanAction}'
            : wake.heard.isEmpty
            ? 'Say the name, then your command'
            : wake.heard,
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: (armed || working)
              ? AppColors.sun.withValues(alpha: 0.16)
              : muted.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        child: Row(
          children: [
            Icon(
              armed ? Icons.graphic_eq_rounded : Icons.mic_none_rounded,
              size: 18,
              color: (armed || working) ? AppColors.sun : muted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      style: text.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
