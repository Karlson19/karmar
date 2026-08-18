import 'parse.dart';

/// One point in the local sensor time-series (v2 spec 3.4). Appended whenever
/// `sensors/lastUpdated` changes, kept for 7 days, then pruned.
class SensorReading {
  const SensorReading({
    required this.timestamp,
    required this.temperature,
    required this.humidity,
    required this.lux,
  });

  /// Unix ms.
  final int timestamp;
  final double temperature;
  final double humidity;
  final int lux;

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(timestamp);

  Map<String, Object?> toMap() => {
    't': timestamp,
    'temp': temperature,
    'hum': humidity,
    'lux': lux,
  };

  factory SensorReading.fromMap(Map<String, Object?> map) => SensorReading(
    timestamp: asInt(map['t']),
    temperature: asDouble(map['temp']),
    humidity: asDouble(map['hum']),
    lux: asInt(map['lux']),
  );
}
