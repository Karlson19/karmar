import 'package:flutter/material.dart';

/// One hour of forecast.
class HourlyForecast {
  const HourlyForecast({
    required this.time,
    required this.temperature,
    required this.weatherCode,
  });

  final DateTime time;
  final double temperature;

  /// WMO weather code: 0 clear, 1 mainly clear, 2 partly cloudy, 3 overcast,
  /// 45+ fog/rain/storm.
  final int weatherCode;

  /// "Clear or mostly clear" as spec 3.3 puts it — codes 0 and 1.
  bool get isClear => weatherCode == 0 || weatherCode == 1;

  String get conditionLabel => switch (weatherCode) {
    0 => 'Clear',
    1 => 'Mostly clear',
    2 => 'Partly cloudy',
    3 => 'Overcast',
    45 || 48 => 'Foggy',
    51 || 53 || 55 || 56 || 57 => 'Drizzle',
    61 || 63 || 65 || 66 || 67 => 'Rain',
    71 || 73 || 75 || 77 => 'Snow',
    80 || 81 || 82 => 'Showers',
    95 || 96 || 99 => 'Storm',
    _ => 'Mixed',
  };

  IconData get icon => switch (weatherCode) {
    0 || 1 => Icons.wb_sunny_rounded,
    2 => Icons.wb_cloudy_outlined,
    3 => Icons.cloud_rounded,
    45 || 48 => Icons.foggy,
    51 ||
    53 ||
    55 ||
    56 ||
    57 ||
    61 ||
    63 ||
    65 ||
    66 ||
    67 ||
    80 ||
    81 ||
    82 => Icons.water_drop_outlined,
    71 || 73 || 75 || 77 => Icons.ac_unit_rounded,
    95 || 96 || 99 => Icons.thunderstorm_outlined,
    _ => Icons.wb_cloudy_outlined,
  };
}

/// A day's forecast for the user's location (v2 spec 3.3).
class WeatherForecast {
  const WeatherForecast({required this.hours, required this.fetchedAt});

  final List<HourlyForecast> hours;
  final DateTime fetchedAt;

  /// The forecast covering roughly now.
  HourlyForecast? get current {
    final now = DateTime.now();
    for (final h in hours) {
      if (h.time.isAfter(now.subtract(const Duration(minutes: 30)))) return h;
    }
    return hours.isEmpty ? null : hours.last;
  }

  /// Today's high, for the Home strip.
  double? get todayHigh {
    final today = hours.where((h) => h.time.day == DateTime.now().day);
    if (today.isEmpty) return null;
    return today.map((h) => h.temperature).reduce((a, b) => a > b ? a : b);
  }

  /// The next [count] hourly entries from now, for the forecast strip.
  List<HourlyForecast> nextHours(int count) {
    final now = DateTime.now();
    return hours.where((h) => h.time.isAfter(now)).take(count).toList();
  }

  /// The next two hours (spec 3.3).
  List<HourlyForecast> get nextTwoHours {
    final now = DateTime.now();
    final end = now.add(const Duration(hours: 2));
    return hours
        .where((h) => h.time.isAfter(now) && !h.time.isAfter(end))
        .toList();
  }

  /// True when the next two hours are clear/mostly clear AND hotter than the
  /// user's temperature threshold — the "close it now" trigger (spec 3.3).
  bool heatWindowAhead(double tempThreshold) {
    final next = nextTwoHours;
    if (next.isEmpty) return false;
    return next.any((h) => h.isClear && h.temperature > tempThreshold);
  }

  /// The hottest clear hour in the next two, used for the prompt copy.
  HourlyForecast? peakAhead(double tempThreshold) {
    final candidates = nextTwoHours
        .where((h) => h.isClear && h.temperature > tempThreshold)
        .toList();
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.temperature.compareTo(a.temperature));
    return candidates.first;
  }
}
