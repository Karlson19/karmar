import 'parse.dart';

/// `smartcurtain/settings` — read and written by the app.
class CurtainSettings {
  const CurtainSettings({
    required this.mode,
    required this.automationEnabled,
    required this.luxThreshold,
    required this.tempThreshold,
  });

  /// "manual" or "auto". Mirrors [automationEnabled] (Section 5.4).
  final String mode;

  final bool automationEnabled;

  /// 0 to 4095 — close the curtain when brighter than this.
  final int luxThreshold;

  /// Degrees C — close the curtain when hotter than this.
  final double tempThreshold;

  static const empty = CurtainSettings(
    mode: 'manual',
    automationEnabled: false,
    luxThreshold: 2500,
    tempThreshold: 28,
  );

  bool get isAuto => mode == 'auto';

  factory CurtainSettings.fromMap(Map<String, Object?> map) => CurtainSettings(
    mode: asString(map['mode'], 'manual'),
    automationEnabled: asBool(map['automationEnabled']),
    luxThreshold: asInt(map['luxThreshold'], 2500).clamp(0, 4095),
    tempThreshold: asDouble(map['tempThreshold'], 28),
  );

  CurtainSettings copyWith({
    String? mode,
    bool? automationEnabled,
    int? luxThreshold,
    double? tempThreshold,
  }) => CurtainSettings(
    mode: mode ?? this.mode,
    automationEnabled: automationEnabled ?? this.automationEnabled,
    luxThreshold: luxThreshold ?? this.luxThreshold,
    tempThreshold: tempThreshold ?? this.tempThreshold,
  );
}
