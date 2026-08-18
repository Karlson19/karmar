import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../weather_forecast.dart';
import '../weather_providers.dart';
import 'sky_painter.dart';

/// The live weather hero: a breathing sky that matches the real conditions and
/// the real time of day, the current temperature, and the hours ahead.
///
/// Replaces the old one-line strip. Still one card, still amber-accented, but
/// it earns its place by actually showing the sky the curtain is dealing with.
class WeatherCard extends ConsumerStatefulWidget {
  const WeatherCard({super.key});

  @override
  ConsumerState<WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends ConsumerState<WeatherCard>
    with SingleTickerProviderStateMixin {
  // Created eagerly, not lazily: build() returns early when weather is off, so
  // a `late final` controller would first be constructed inside dispose() —
  // creating a ticker on an already-deactivated widget.
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 20))
      ..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(weatherEnabledProvider)) return const SizedBox.shrink();

    final async = ref.watch(weatherForecastProvider);
    final forecast = async.value;
    final current = forecast?.current;

    if (current == null) {
      return _WeatherPlaceholder(loading: async.isLoading);
    }

    final heat = ref.watch(heatWindowProvider);
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final dayFraction = (now.hour * 60 + now.minute) / (24 * 60);

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: SizedBox(
          height: 226,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The living sky.
              AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  painter: SkyPainter(
                    t: reducedMotion ? 0 : _c.value * 2 * math.pi,
                    dayFraction: dayFraction,
                    cloudiness: _cloudiness(current.weatherCode),
                    rain: _rain(current.weatherCode),
                    isDark: isDark,
                  ),
                ),
              ),
              // A scrim so text stays readable against any sky.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.05),
                      Colors.black.withValues(alpha: 0.42),
                    ],
                  ),
                ),
              ),
              _CardContent(forecast: forecast!, current: current, heat: heat),
            ],
          ),
        ),
      ),
    );
  }

  /// WMO code → how much cloud to draw.
  static double _cloudiness(int code) => switch (code) {
    0 => 0.0,
    1 => 0.22,
    2 => 0.55,
    3 => 0.9,
    45 || 48 => 0.95,
    51 || 53 || 55 || 56 || 57 => 0.8,
    61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => 0.9,
    71 || 73 || 75 || 77 => 0.85,
    95 || 96 || 99 => 1.0,
    _ => 0.5,
  };

  /// WMO code → how hard it is raining.
  static double _rain(int code) => switch (code) {
    51 || 53 || 56 => 0.35,
    55 || 57 => 0.5,
    61 || 66 || 80 => 0.6,
    63 || 81 => 0.8,
    65 || 67 || 82 => 1.0,
    95 || 96 || 99 => 0.9,
    _ => 0.0,
  };
}

class _CardContent extends StatelessWidget {
  const _CardContent({
    required this.forecast,
    required this.current,
    required this.heat,
  });

  final WeatherForecast forecast;
  final HourlyForecast current;
  final HourlyForecast? heat;

  @override
  Widget build(BuildContext context) {
    final high = forecast.todayHigh;
    const onSky = Colors.white;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Outside',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w600,
                        color: onSky.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          current.temperature.toStringAsFixed(0),
                          style: GoogleFonts.fraunces(
                            fontSize: 54,
                            height: 1.0,
                            fontWeight: FontWeight.w600,
                            color: onSky,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '°',
                            style: GoogleFonts.fraunces(
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              color: onSky.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      high == null
                          ? current.conditionLabel
                          : '${current.conditionLabel} · high '
                                '${high.toStringAsFixed(0)}°',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: onSky.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              if (heat != null) const _HeatBadge(),
            ],
          ),
          const Spacer(),
          _HourStrip(hours: forecast.nextHours(5)),
        ],
      ),
    );
  }
}

/// The next few hours, so a heat spell is visible before it arrives.
class _HourStrip extends StatelessWidget {
  const _HourStrip({required this.hours});
  final List<HourlyForecast> hours;

  @override
  Widget build(BuildContext context) {
    if (hours.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final h in hours)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                DateFormat('HH:mm').format(h.time),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 5),
              Icon(
                h.icon,
                size: 17,
                color: h.isClear
                    ? const Color(0xFFFFD79A)
                    : Colors.white.withValues(alpha: 0.85),
              ),
              const SizedBox(height: 5),
              Text(
                '${h.temperature.toStringAsFixed(0)}°',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _HeatBadge extends StatelessWidget {
  const _HeatBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.sun.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            size: 14,
            color: AppColors.dusk,
          ),
          const SizedBox(width: 5),
          Text(
            'Heat ahead',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.dusk,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown while the first forecast is loading, or if it could not be fetched.
class _WeatherPlaceholder extends StatelessWidget {
  const _WeatherPlaceholder({required this.loading});
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final muted = context.semantic.muted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Container(
        height: 86,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: muted.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppTheme.radius),
        ),
        child: Row(
          children: [
            Icon(
              loading ? Icons.cloud_queue_rounded : Icons.cloud_off_rounded,
              color: muted,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                loading
                    ? 'Checking the sky…'
                    : "Can't reach the forecast right now. KARMAR will try "
                          'again shortly.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
