import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/providers.dart';
import '../../services/history_store.dart';
import 'weather_forecast.dart';
import 'weather_service.dart';

final weatherServiceProvider = Provider<WeatherService>((ref) {
  final service = WeatherService();
  ref.onDispose(service.dispose);
  return service;
});

/// Whether weather pre-emption is switched on. Off by default (spec 3.3).
class WeatherEnabledNotifier extends Notifier<bool> {
  @override
  bool build() {
    final store = ref.watch(historyStoreProvider);
    return store?.getBool(HistoryStore.weatherEnabledKey) ?? false;
  }

  Future<void> set(bool value) async {
    final store = ref.read(historyStoreProvider);
    await store?.setBool(HistoryStore.weatherEnabledKey, value);
    state = value;
  }
}

final weatherEnabledProvider = NotifierProvider<WeatherEnabledNotifier, bool>(
  WeatherEnabledNotifier.new,
);

/// The forecast, refreshed every 3 hours while enabled (spec 3.3).
/// Returns null when the feature is off or the fetch failed.
final weatherForecastProvider = FutureProvider<WeatherForecast?>((ref) async {
  if (!ref.watch(weatherEnabledProvider)) return null;

  // Refresh on a 3-hour cadence for as long as anything is listening.
  final timer = Timer.periodic(
    const Duration(hours: 3),
    (_) => ref.invalidateSelf(),
  );
  ref.onDispose(timer.cancel);

  return ref.watch(weatherServiceProvider).fetch();
});

/// True when a hot, clear window is coming in the next two hours and the user
/// hasn't already been prompted for it.
final heatWindowProvider = Provider<HourlyForecast?>((ref) {
  if (!ref.watch(weatherEnabledProvider)) return null;
  final forecast = ref.watch(weatherForecastProvider).value;
  if (forecast == null) return null;
  final threshold = ref.watch(settingsProvider).value?.tempThreshold ?? 28;
  return forecast.peakAhead(threshold);
});
