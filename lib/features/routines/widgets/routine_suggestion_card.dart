import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/app_card.dart';
import '../routine_providers.dart';

/// A quiet, dismissible offer to turn a detected habit into a real schedule
/// (v2 spec 3.2). Never modal, never blocking, and it never acts on its own —
/// accepting is always the user's choice.
class RoutineSuggestionCard extends ConsumerStatefulWidget {
  const RoutineSuggestionCard({super.key});

  @override
  ConsumerState<RoutineSuggestionCard> createState() =>
      _RoutineSuggestionCardState();
}

class _RoutineSuggestionCardState extends ConsumerState<RoutineSuggestionCard> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final routine = ref.watch(routineSuggestionProvider);
    if (routine == null) return const SizedBox.shrink();

    final store = ref.read(historyStoreProvider);
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;

    Future<void> accept() async {
      setState(() => _busy = true);
      try {
        await ref
            .read(curtainRepositoryProvider)
            .addSchedule(routine.toScheduleEntry());
        await store?.acceptRoutine(routine.key);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Added — your curtain will ${routine.verb} at '
              '${routine.timeLabel} on ${routine.daysLabel}.',
            ),
          ),
        );
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Couldn't save that schedule. Try again in a moment.",
            ),
          ),
        );
      } finally {
        if (mounted) setState(() => _busy = false);
        ref.invalidate(learnedRoutinesProvider);
      }
    }

    Future<void> dismiss() async {
      await store?.dismissRoutine(routine.key);
      ref.invalidate(learnedRoutinesProvider);
    }

    // Owns its own bottom spacing so the host list needs no conditional gap.
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 32,
                  width: 32,
                  decoration: BoxDecoration(
                    color: AppColors.sun.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    size: 18,
                    color: AppColors.sun,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'A pattern KARMAR noticed',
                    style: text.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(routine.suggestion, style: text.bodyMedium),
            const SizedBox(height: 6),
            Text(
              'Based on ${routine.occurrences} times you did it yourself.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      foregroundColor: muted,
                      side: BorderSide(color: muted.withValues(alpha: 0.4)),
                    ),
                    onPressed: _busy ? null : dismiss,
                    child: const Text('Not now'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: _busy ? null : accept,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Create schedule'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
