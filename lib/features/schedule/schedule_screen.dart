import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/schedule_entry.dart';
import '../../providers/providers.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/skeleton.dart';
import 'schedule_edit_sheet.dart';

/// Schedule: automated open and close times. Reads and writes `schedule/`
/// (Section 5.3).
class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    ScheduleEntry? existing,
  }) async {
    final result = await showModalBottomSheet<ScheduleEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ScheduleEditSheet(entry: existing),
    );
    if (result == null) return;
    final repo = ref.read(curtainRepositoryProvider);
    if (result.id.isEmpty) {
      await repo.addSchedule(result);
    } else {
      await repo.updateSchedule(result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedules = ref.watch(schedulesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Schedule')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context, ref),
        backgroundColor: AppColors.sun,
        foregroundColor: AppColors.dusk,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add schedule'),
      ),
      body: SafeArea(
        top: false,
        child: schedules.when(
          loading: () => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: const [
              Skeleton(height: 92, radius: AppTheme.radius),
              SizedBox(height: 12),
              Skeleton(height: 92, radius: AppTheme.radius),
            ],
          ),
          error: (_, _) => const _ScheduleError(),
          data: (list) {
            if (list.isEmpty) return const _EmptySchedules();
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _ScheduleRow(
                entry: list[i],
                onEdit: () => _openEditor(context, ref, existing: list[i]),
                onToggle: (v) => ref
                    .read(curtainRepositoryProvider)
                    .setScheduleEnabled(list[i].id, v),
                onDelete: () => _confirmDelete(context, ref, list[i]),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ScheduleEntry entry,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this schedule?'),
        content: Text(
          'The curtain will no longer open at ${entry.openTime} or close at '
          '${entry.closeTime}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(curtainRepositoryProvider).deleteSchedule(entry.id);
    }
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    required this.entry,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final ScheduleEntry entry;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;

    return AppCard(
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    _TimeChip(
                      icon: Icons.wb_sunny_rounded,
                      time: entry.openTime,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: muted,
                      ),
                    ),
                    _TimeChip(
                      icon: Icons.nightlight_round,
                      time: entry.closeTime,
                    ),
                  ],
                ),
              ),
              Switch(value: entry.enabled, onChanged: onToggle),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.event_repeat_rounded, size: 15, color: muted),
              const SizedBox(width: 6),
              Expanded(child: Text(entry.daysSummary, style: text.bodySmall)),
              IconButton(
                onPressed: onDelete,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: muted,
                ),
                tooltip: 'Delete',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({required this.icon, required this.time});
  final IconData icon;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.sun),
        const SizedBox(width: 6),
        Text(time, style: Theme.of(context).textTheme.titleLarge),
      ],
    );
  }
}

class _EmptySchedules extends StatelessWidget {
  const _EmptySchedules();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 72,
              width: 72,
              decoration: BoxDecoration(
                color: AppColors.sun.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.schedule_rounded,
                size: 34,
                color: AppColors.sun,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No schedules yet',
              style: text.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Add one to open and close your curtain automatically.',
              style: text.bodyMedium?.copyWith(color: muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleError extends StatelessWidget {
  const _ScheduleError();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 40,
              color: context.semantic.muted,
            ),
            const SizedBox(height: 16),
            Text(
              'Can\'t load your schedules',
              style: text.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Check your connection and try again in a moment.',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
