import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/control_state.dart';
import '../../models/curtain_position.dart';
import '../../models/sensor_data.dart';
import '../../providers/providers.dart';
import '../../theme/app_theme.dart';
import '../../utils/relative_time.dart';
import '../../widgets/app_card.dart';
import '../../widgets/offline_notice.dart';
import '../../widgets/skeleton.dart';
import '../routines/widgets/routine_suggestion_card.dart';
import '../voice/voice_sheet.dart';
import '../voice/widgets/wake_word_banner.dart';
import '../weather/widgets/weather_card.dart';
import '../weather/widgets/weather_strip.dart';
import 'widgets/device_pill.dart';
import 'widgets/light_curtain.dart';
import 'widgets/moved_by_chip.dart';
import 'widgets/sensor_card.dart';

/// Home (Dashboard): the at-a-glance, read-only live view (Section 5.1).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final position = ref.watch(positionProvider);
    final sensors = ref.watch(sensorsProvider);
    final online = ref.watch(deviceOnlineProvider);
    final source =
        ref.watch(controlProvider).value?.source ?? CommandSource.none;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Today'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: DevicePill(online: online)),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _CurtainHero(
              position: position.value ?? CurtainPosition.empty,
              loading: position.isLoading && !position.hasValue,
            ),
            if (source.isKnown) ...[
              const SizedBox(height: 14),
              MovedByChip(source: source),
            ],
            const SizedBox(height: 18),
            Center(
              child: FilledButton.icon(
                onPressed: () => showVoiceSheet(context),
                icon: const Icon(Icons.mic_rounded, size: 20),
                label: const Text('Speak to your curtain'),
              ),
            ),
            const SizedBox(height: 24),
            const WakeWordBanner(),
            if (!online) ...[const OfflineNotice(), const SizedBox(height: 20)],
            // Anticipatory and learned suggestions — both offered, never acted
            // on unilaterally (spec 3.2 / 3.3).
            const WeatherCard(),
            const WeatherPrompt(),
            const RoutineSuggestionCard(),
            Text('Room now', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            _SensorRow(sensors: sensors),
            const SizedBox(height: 16),
            _LastUpdated(sensors: sensors),
          ],
        ),
      ),
    );
  }
}

class _CurtainHero extends StatelessWidget {
  const _CurtainHero({required this.position, required this.loading});

  final CurtainPosition position;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          SizedBox(
            width: 220,
            child: LightCurtain(
              open: position.current,
              moving: position.state.isMoving,
            ),
          ),
          const SizedBox(height: 22),
          if (loading)
            const Skeleton(height: 64, width: 140)
          else
            // The number rolls in step with the curtain's travel.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: position.current, end: position.current),
              duration: reducedMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 900),
              curve: Curves.easeInOutCubic,
              builder: (context, v, _) =>
                  Text('${v.round()}%', style: text.displayLarge),
            ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (position.state.isMoving) ...[
                SizedBox(
                  height: 14,
                  width: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: muted,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                position.state.label,
                style: text.titleMedium?.copyWith(color: muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SensorRow extends StatelessWidget {
  const _SensorRow({required this.sensors});

  final AsyncValue<SensorData> sensors;

  @override
  Widget build(BuildContext context) {
    final data = sensors.value;
    final loading = sensors.isLoading && !sensors.hasValue;

    Widget card(IconData icon, String label, String value, [String? caption]) {
      // IntrinsicHeight (below) equalises the three cards to their real content
      // height, so no fixed pixel height is needed and nothing overflows.
      return loading
          ? const SizedBox(
              height: 118,
              child: Skeleton(radius: AppTheme.radius),
            )
          : SensorCard(
              icon: icon,
              label: label,
              value: value,
              caption: caption,
            );
    }

    final s = data ?? SensorData.empty;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: card(
              Icons.thermostat_rounded,
              'Temperature',
              '${s.temperature.toStringAsFixed(1)}°',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: card(
              Icons.water_drop_outlined,
              'Humidity',
              '${s.humidity.round()}%',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: card(
              Icons.light_mode_outlined,
              'Light',
              s.lightLevel.label,
              '${s.lux}',
            ),
          ),
        ],
      ),
    );
  }
}

class _LastUpdated extends StatelessWidget {
  const _LastUpdated({required this.sensors});

  final AsyncValue<SensorData> sensors;

  @override
  Widget build(BuildContext context) {
    final data = sensors.value;
    if (data == null) return const SizedBox.shrink();
    return Row(
      children: [
        Icon(Icons.update_rounded, size: 14, color: context.semantic.muted),
        const SizedBox(width: 6),
        Text(
          'Updated ${relativeTime(data.lastUpdated)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
