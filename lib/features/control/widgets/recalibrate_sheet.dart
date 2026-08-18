import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';

/// Lets the user tell KARMAR where the curtain really is.
///
/// The controller counts steps rather than sensing position, so after a power
/// blip mid-move — or if the motor skipped under load — its idea of the
/// position can drift from the fabric. Everything downstream then goes wrong,
/// including the direction it travels. This is the fix from the user's side:
/// look at the window, say what you see.
Future<void> showRecalibrateSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const RecalibrateSheet(),
  );
}

class RecalibrateSheet extends ConsumerStatefulWidget {
  const RecalibrateSheet({super.key});

  @override
  ConsumerState<RecalibrateSheet> createState() => _RecalibrateSheetState();
}

class _RecalibrateSheetState extends ConsumerState<RecalibrateSheet> {
  double _actual = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _actual =
        ref.read(positionProvider).value?.current.clamp(0, 100).toDouble() ?? 0;
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(curtainRepositoryProvider).calibrateTo(_actual.round());
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Set to ${_actual.round()}%. Your curtain and KARMAR agree again.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't reach your curtain. Try again in a moment."),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text('Where is the curtain really?', style: text.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Look at your window and set this to match what you see. '
              'KARMAR will take your word for it and stop guessing — nothing '
              'moves while you do this.',
              style: text.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: 22),
            Center(
              child: Text(
                '${_actual.round()}%',
                style: text.displayMedium?.copyWith(color: AppColors.sun),
              ),
            ),
            Slider(
              value: _actual,
              max: 100,
              divisions: 20,
              label: '${_actual.round()}%',
              onChanged: _busy ? null : (v) => setState(() => _actual = v),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Closed', style: text.bodySmall),
                Text('Open', style: text.bodySmall),
              ],
            ),
            const SizedBox(height: 18),
            // The two cases that actually happen after a power blip.
            Row(
              children: [
                Expanded(
                  child: _QuickSet(
                    label: 'Fully closed',
                    icon: Icons.nightlight_round,
                    onTap: _busy ? null : () => setState(() => _actual = 0),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickSet(
                    label: 'Fully open',
                    icon: Icons.wb_sunny_rounded,
                    onTap: _busy ? null : () => setState(() => _actual = 100),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('That\'s where it is'),
              ),
            ),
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
    );
  }
}

class _QuickSet extends StatelessWidget {
  const _QuickSet({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.duskSurface : AppColors.linen,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: AppColors.sun),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
