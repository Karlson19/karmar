import 'parse.dart';

/// `smartcurtain/sensors` — read only (written by the ESP32).
class SensorData {
  const SensorData({
    required this.temperature,
    required this.humidity,
    required this.lux,
    required this.lastUpdated,
  });

  /// Degrees Celsius.
  final double temperature;

  /// Percent.
  final double humidity;

  /// Raw light level, 0 to 4095.
  final int lux;

  /// Unix ms timestamp of the last sensor write.
  final int lastUpdated;

  static const empty = SensorData(
    temperature: 0,
    humidity: 0,
    lux: 0,
    lastUpdated: 0,
  );

  factory SensorData.fromMap(Map<String, Object?> map) => SensorData(
    temperature: asDouble(map['temperature']),
    humidity: asDouble(map['humidity']),
    lux: asInt(map['lux']),
    lastUpdated: asInt(map['lastUpdated']),
  );

  /// A friendly label for the raw lux reading (Section 5.1).
  LightLevel get lightLevel => LightLevel.fromLux(lux);
}

/// Human label for a raw lux reading. Thresholds from Section 5.1.
enum LightLevel {
  dark('Dark'),
  dim('Dim'),
  bright('Bright'),
  veryBright('Very bright');

  const LightLevel(this.label);
  final String label;

  static LightLevel fromLux(int lux) {
    if (lux < 800) return LightLevel.dark;
    if (lux < 2200) return LightLevel.dim;
    if (lux < 3200) return LightLevel.bright;
    return LightLevel.veryBright;
  }
}
