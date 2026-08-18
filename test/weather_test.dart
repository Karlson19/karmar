// v2 spec 3.3 — weather pre-emption. The trigger rule is "next 2 hours clear
// or mostly clear AND above the user's tempThreshold", so it is pinned here.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:karmar/features/weather/weather_forecast.dart';
import 'package:karmar/features/weather/weather_service.dart';

/// Builds an Open-Meteo shaped response starting at [start].
String openMeteoBody({
  required DateTime start,
  required List<double> temps,
  required List<int> codes,
}) {
  String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}T'
      '${d.hour.toString().padLeft(2, '0')}:00';
  return jsonEncode({
    'timezone': 'Africa/Accra',
    'hourly_units': {'temperature_2m': '°C', 'weather_code': 'wmo code'},
    'hourly': {
      'time': [
        for (var i = 0; i < temps.length; i++)
          iso(start.add(Duration(hours: i))),
      ],
      'temperature_2m': temps,
      'weather_code': codes,
    },
  });
}

void main() {
  group('Parsing Open-Meteo', () {
    test('reads hourly temperature and weather code', () {
      final body = openMeteoBody(
        start: DateTime(2026, 8, 12, 6),
        temps: [23.7, 25.1, 28.9],
        codes: [3, 1, 0],
      );
      final forecast = WeatherService.parse(body)!;
      expect(forecast.hours, hasLength(3));
      expect(forecast.hours[0].temperature, 23.7);
      expect(forecast.hours[2].weatherCode, 0);
      expect(forecast.hours[2].isClear, isTrue);
      expect(forecast.hours[0].isClear, isFalse, reason: 'code 3 is overcast');
    });

    test('malformed or empty payloads return null, never throw', () {
      expect(WeatherService.parse('not json'), isNull);
      expect(WeatherService.parse('{}'), isNull);
      expect(WeatherService.parse(jsonEncode({'hourly': {}})), isNull);
    });
  });

  group('Condition labels (WMO codes)', () {
    HourlyForecast at(int code) => HourlyForecast(
      time: DateTime.now(),
      temperature: 25,
      weatherCode: code,
    );

    test('clear and mostly clear are the trigger conditions', () {
      expect(at(0).isClear, isTrue);
      expect(at(1).isClear, isTrue);
      expect(at(2).isClear, isFalse); // partly cloudy
      expect(at(3).isClear, isFalse); // overcast
      expect(at(61).isClear, isFalse); // rain
    });

    test('labels read in plain language', () {
      expect(at(0).conditionLabel, 'Clear');
      expect(at(3).conditionLabel, 'Overcast');
      expect(at(95).conditionLabel, 'Storm');
    });
  });

  group('Heat window trigger (spec 3.3)', () {
    /// A forecast whose next two hours are [temps]/[codes].
    WeatherForecast ahead(List<double> temps, List<int> codes) {
      final base = DateTime.now();
      return WeatherForecast(
        hours: [
          for (var i = 0; i < temps.length; i++)
            HourlyForecast(
              // +30min, +90min: both inside the two-hour window.
              time: base.add(Duration(minutes: 30 + i * 60)),
              temperature: temps[i],
              weatherCode: codes[i],
            ),
        ],
        fetchedAt: base,
      );
    }

    test('fires when clear AND above the threshold', () {
      final f = ahead([31, 33], [0, 1]);
      expect(f.heatWindowAhead(28), isTrue);
      expect(f.peakAhead(28)!.temperature, 33);
    });

    test('does not fire when hot but overcast', () {
      expect(ahead([34, 35], [3, 3]).heatWindowAhead(28), isFalse);
    });

    test('does not fire when clear but below the threshold', () {
      expect(ahead([22, 24], [0, 1]).heatWindowAhead(28), isFalse);
    });

    test('respects the user\'s own threshold', () {
      final f = ahead([29, 30], [0, 0]);
      expect(f.heatWindowAhead(28), isTrue, reason: '29 > 28');
      expect(f.heatWindowAhead(32), isFalse, reason: '30 < 32');
    });

    test('ignores hours beyond the next two', () {
      final base = DateTime.now();
      final f = WeatherForecast(
        hours: [
          // A scorching clear hour, but five hours away.
          HourlyForecast(
            time: base.add(const Duration(hours: 5)),
            temperature: 38,
            weatherCode: 0,
          ),
        ],
        fetchedAt: base,
      );
      expect(f.heatWindowAhead(28), isFalse);
    });

    test('an empty forecast never fires', () {
      final f = WeatherForecast(hours: const [], fetchedAt: DateTime.now());
      expect(f.heatWindowAhead(28), isFalse);
      expect(f.peakAhead(28), isNull);
    });
  });
}
