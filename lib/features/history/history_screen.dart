import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/curtain_event.dart';
import '../../models/sensor_reading.dart';
import '../../providers/providers.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import 'widgets/history_chart.dart';

/// History: temperature, humidity and light over time, with curtain commands
/// overlaid (v2 spec 3.4). This is the view for the question "does the
/// automation actually work?"
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  bool _week = false;

  Duration get _window =>
      _week ? const Duration(days: 7) : const Duration(hours: 24);

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(historyStoreProvider);
    // Rebuild as new readings land so the charts stay live.
    ref.watch(sensorsProvider);

    final readings = store?.readingsWithin(_window) ?? const <SensorReading>[];
    final events = store?.eventsWithin(_window) ?? const <CurtainEvent>[];

    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _RangeToggle(
              week: _week,
              onChanged: (v) => setState(() => _week = v),
            ),
            const SizedBox(height: 18),
            if (readings.isEmpty)
              _EmptyHistory(week: _week)
            else ...[
              HistoryChart(
                title: 'Temperature',
                unit: '°',
                isWeek: _week,
                events: events,
                spots: [
                  for (final r in readings)
                    FlSpot(r.timestamp.toDouble(), r.temperature),
                ],
              ),
              const SizedBox(height: 14),
              HistoryChart(
                title: 'Humidity',
                unit: '%',
                isWeek: _week,
                events: events,
                minY: 0,
                maxY: 100,
                spots: [
                  for (final r in readings)
                    FlSpot(r.timestamp.toDouble(), r.humidity),
                ],
              ),
              const SizedBox(height: 14),
              HistoryChart(
                title: 'Light',
                unit: '',
                isWeek: _week,
                events: events,
                minY: 0,
                spots: [
                  for (final r in readings)
                    FlSpot(r.timestamp.toDouble(), r.lux.toDouble()),
                ],
              ),
              const SizedBox(height: 16),
              const _MarkerLegend(),
            ],
          ],
        ),
      ),
    );
  }
}

class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.week, required this.onChanged});

  final bool week;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget option(String label, bool value) {
      final selected = week == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.sun : Colors.transparent,
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? AppColors.dusk : context.semantic.muted,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.duskSurface : AppColors.linen,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall + 4),
      ),
      child: Row(children: [option('24 hours', false), option('7 days', true)]),
    );
  }
}

class _MarkerLegend extends StatelessWidget {
  const _MarkerLegend();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget dash(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 2, color: c),
        const SizedBox(width: 6),
        Text(label, style: text.bodySmall),
      ],
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        dash(AppColors.leaf, 'Curtain opened'),
        const SizedBox(width: 18),
        dash(AppColors.slate, 'Curtain closed'),
      ],
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.week});
  final bool week;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Container(
            height: 72,
            width: 72,
            decoration: BoxDecoration(
              color: AppColors.sun.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.timeline_rounded,
              size: 34,
              color: AppColors.sun,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No readings yet',
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            week
                ? 'KARMAR keeps a week of room conditions. Leave it running and '
                      'the picture will fill in.'
                : 'KARMAR records the room as your curtain reports it. Readings '
                      'appear here within a minute or two.',
            style: text.bodyMedium?.copyWith(color: context.semantic.muted),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
