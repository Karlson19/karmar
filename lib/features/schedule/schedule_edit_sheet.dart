import 'package:flutter/material.dart';

import '../../models/schedule_entry.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';

/// Bottom sheet for adding or editing a schedule (Section 5.3). Pops with the
/// resulting [ScheduleEntry] on save, or null on cancel.
class ScheduleEditSheet extends StatefulWidget {
  const ScheduleEditSheet({super.key, this.entry});

  /// Null when adding; the existing entry when editing.
  final ScheduleEntry? entry;

  @override
  State<ScheduleEditSheet> createState() => _ScheduleEditSheetState();
}

class _ScheduleEditSheetState extends State<ScheduleEditSheet> {
  late ScheduleEntry _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.entry ?? ScheduleEntry.blank();
  }

  bool get _isEditing => widget.entry != null;

  TimeOfDay _parse(String hhmm) {
    final parts = hhmm.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts.first) ?? 7,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
  }

  String _format(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime({required bool isOpen}) async {
    final initial = _parse(isOpen ? _draft.openTime : _draft.closeTime);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      _draft = isOpen
          ? _draft.copyWith(openTime: _format(picked))
          : _draft.copyWith(closeTime: _format(picked));
    });
  }

  bool get _hasDay => _draft.days.values.any((v) => v);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.semantic.muted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _isEditing ? 'Edit schedule' : 'New schedule',
                style: text.titleLarge,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _TimeField(
                      label: 'Opens',
                      time: _draft.openTime,
                      icon: Icons.wb_sunny_rounded,
                      onTap: () => _pickTime(isOpen: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _TimeField(
                      label: 'Closes',
                      time: _draft.closeTime,
                      icon: Icons.nightlight_round,
                      onTap: () => _pickTime(isOpen: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text('Repeat on', style: text.titleMedium),
              const SizedBox(height: 12),
              _DaySelector(
                days: _draft.days,
                onToggle: (key) => setState(() {
                  final next = Map<String, bool>.from(_draft.days);
                  next[key] = !(next[key] ?? false);
                  _draft = _draft.copyWith(days: next);
                }),
              ),
              if (!_hasDay)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Pick at least one day.',
                    style: text.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _hasDay
                      ? () => Navigator.of(context).pop(_draft)
                      : null,
                  child: const Text('Save schedule'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.time,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String time;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.duskSurface : AppColors.linen,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: AppColors.sun),
                const SizedBox(width: 6),
                Text(label, style: text.bodySmall),
              ],
            ),
            const SizedBox(height: 6),
            Text(time, style: text.displayMedium?.copyWith(fontSize: 30)),
          ],
        ),
      ),
    );
  }
}

class _DaySelector extends StatelessWidget {
  const _DaySelector({required this.days, required this.onToggle});

  final Map<String, bool> days;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final key in scheduleDayKeys)
          _DayToggle(
            label: scheduleDayLabels[key]!,
            selected: days[key] ?? false,
            onTap: () => onToggle(key),
          ),
      ],
    );
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.sun
              : (isDark ? AppColors.duskSurface : AppColors.linen),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: selected ? AppColors.dusk : context.semantic.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
