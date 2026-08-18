import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../providers/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/app_card.dart';
import '../weather_providers.dart';

/// The pre-emptive suggestion: a hot, clear window is coming — offer to close
/// the curtain now. Suggests, never acts (v2 spec 3.3).
///
/// The live conditions themselves live in `WeatherCard`; this is only the
/// call to action, so it can appear and disappear without disturbing the sky.
class WeatherPrompt extends ConsumerStatefulWidget {
  const WeatherPrompt({super.key});

  @override
  ConsumerState<WeatherPrompt> createState() => _WeatherPromptState();
}

class _WeatherPromptState extends ConsumerState<WeatherPrompt> {
  bool _dismissed = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final heat = ref.watch(heatWindowProvider);
    if (heat == null || _dismissed) return const SizedBox.shrink();

    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;

    Future<void> accept() async {
      setState(() => _busy = true);
      try {
        // Written as a weather-sourced move so the override chip can say so.
        await ref
            .read(curtainRepositoryProvider)
            .sendCommand('CLOSE', source: 'weather');
        if (mounted) setState(() => _dismissed = true);
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Couldn't reach your curtain. Try again in a moment.",
            ),
          ),
        );
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }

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
                    Icons.local_fire_department_rounded,
                    size: 18,
                    color: AppColors.sun,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Heat on the way', style: text.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Hot clear weather is coming — around '
              '${heat.temperature.toStringAsFixed(0)}° at '
              '${DateFormat('HH:mm').format(heat.time)}. Close the curtain now '
              'to keep the room cool?',
              style: text.bodyMedium,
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
                    onPressed: _busy
                        ? null
                        : () => setState(() => _dismissed = true),
                    child: const Text('Leave it'),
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
                        : const Text('Close the curtain'),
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
