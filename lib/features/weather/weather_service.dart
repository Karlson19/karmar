import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'weather_forecast.dart';

/// Fetches the local forecast from Open-Meteo (v2 spec 3.3). Open-Meteo needs
/// no API key, so this feature works out of the box.
///
/// Any failure returns null and the UI simply shows nothing — a forecast is a
/// nicety, never a blocker.
class WeatherService {
  WeatherService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Fallback location (KNUST, Kumasi) used when location permission is
  /// refused or unavailable, so the feature still demonstrates.
  static const fallbackLat = 6.6745;
  static const fallbackLon = -1.5716;

  Future<WeatherForecast?> fetch() async {
    final position = await _resolveLocation();
    return fetchAt(position.$1, position.$2);
  }

  Future<WeatherForecast?> fetchAt(double lat, double lon) async {
    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=$lat&longitude=$lon'
      '&hourly=temperature_2m,weather_code'
      '&forecast_days=2&timezone=auto',
    );
    try {
      final resp = await _client.get(uri).timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      return parse(resp.body);
    } catch (_) {
      return null;
    }
  }

  /// Parses an Open-Meteo response. Public and static so it can be unit-tested
  /// without any network.
  static WeatherForecast? parse(String body) {
    try {
      final json = jsonDecode(body) as Map<String, Object?>;
      final hourly = json['hourly'] as Map<String, Object?>?;
      if (hourly == null) return null;

      final times = (hourly['time'] as List?)?.cast<String>() ?? const [];
      final temps = (hourly['temperature_2m'] as List?) ?? const [];
      final codes = (hourly['weather_code'] as List?) ?? const [];
      if (times.isEmpty) return null;

      final hours = <HourlyForecast>[];
      for (var i = 0; i < times.length; i++) {
        if (i >= temps.length || i >= codes.length) break;
        final t = DateTime.tryParse(times[i]);
        final temp = temps[i];
        final code = codes[i];
        if (t == null || temp is! num || code is! num) continue;
        hours.add(
          HourlyForecast(
            time: t,
            temperature: temp.toDouble(),
            weatherCode: code.round(),
          ),
        );
      }
      if (hours.isEmpty) return null;
      return WeatherForecast(hours: hours, fetchedAt: DateTime.now());
    } catch (_) {
      return null;
    }
  }

  /// Best-effort device location, falling back to [fallbackLat]/[fallbackLon].
  Future<(double, double)> _resolveLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return (fallbackLat, fallbackLon);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return (fallbackLat, fallbackLon);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return (pos.latitude, pos.longitude);
    } catch (_) {
      return (fallbackLat, fallbackLon);
    }
  }

  void dispose() => _client.close();
}
