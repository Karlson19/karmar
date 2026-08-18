import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../models/curtain_event.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/app_card.dart';

/// One metric plotted over time, with curtain open/close events overlaid as
/// vertical markers so the correlation between light, heat and curtain state
/// is visible at a glance (v2 spec 3.4).
class HistoryChart extends StatelessWidget {
  const HistoryChart({
    super.key,
    required this.title,
    required this.unit,
    required this.spots,
    required this.events,
    required this.isWeek,
    this.minY,
    this.maxY,
  });

  final String title;
  final String unit;

  /// x = unix ms as double, y = the value.
  final List<FlSpot> spots;
  final List<CurtainEvent> events;

  /// True for the 7-day range, false for 24 hours — changes axis labelling.
  final bool isWeek;

  final double? minY;
  final double? maxY;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;

    if (spots.isEmpty) {
      return AppCard(
        child: SizedBox(
          height: 150,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.show_chart_rounded, color: muted, size: 28),
                const SizedBox(height: 10),
                Text(title, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Nothing recorded yet for this range.',
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final latest = spots.last.y;
    final minX = spots.first.x;
    final maxX = spots.last.x;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: text.titleMedium),
              const Spacer(),
              Text(
                '${_format(latest)}$unit',
                style: text.titleLarge?.copyWith(color: AppColors.sun),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: LineChart(
              LineChartData(
                minX: minX,
                maxX: maxX == minX ? minX + 1 : maxX,
                minY: minY,
                maxY: maxY,
                clipData: const FlClipData.all(),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: muted.withValues(alpha: 0.15),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 38,
                      getTitlesWidget: (value, meta) => Text(
                        _format(value),
                        style: text.bodySmall?.copyWith(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      interval: (maxX - minX) / 3 <= 0
                          ? null
                          : (maxX - minX) / 3,
                      getTitlesWidget: (value, meta) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _timeLabel(value),
                          style: text.bodySmall?.copyWith(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
                ),
                // Curtain commands as dashed vertical markers.
                extraLinesData: ExtraLinesData(
                  verticalLines: [
                    for (final e in events)
                      if (e.timestamp >= minX && e.timestamp <= maxX)
                        VerticalLine(
                          x: e.timestamp.toDouble(),
                          color:
                              (e.command == 'OPEN'
                                      ? AppColors.leaf
                                      : AppColors.slate)
                                  .withValues(alpha: 0.55),
                          strokeWidth: 1.5,
                          dashArray: const [4, 4],
                        ),
                  ],
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => AppColors.dusk,
                    getTooltipItems: (touched) => [
                      for (final t in touched)
                        LineTooltipItem(
                          '${_format(t.y)}$unit\n${_fullLabel(t.x)}',
                          TextStyle(
                            color: AppColors.sky,
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.25,
                    preventCurveOverShooting: true,
                    color: AppColors.sun,
                    barWidth: 2.5,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.sun.withValues(alpha: 0.28),
                          AppColors.sun.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _format(double v) =>
      v.abs() >= 100 ? v.round().toString() : v.toStringAsFixed(1);

  String _timeLabel(double ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms.round());
    return isWeek ? DateFormat('E').format(d) : DateFormat('HH:mm').format(d);
  }

  String _fullLabel(double ms) => DateFormat(
    'E HH:mm',
  ).format(DateTime.fromMillisecondsSinceEpoch(ms.round()));
}
