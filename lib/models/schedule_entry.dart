import 'parse.dart';

/// Ordered day keys used throughout the schedule feature.
const scheduleDayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

const scheduleDayLabels = {
  'mon': 'Mon',
  'tue': 'Tue',
  'wed': 'Wed',
  'thu': 'Thu',
  'fri': 'Fri',
  'sat': 'Sat',
  'sun': 'Sun',
};

/// One child of `smartcurtain/schedule/{autoId}`.
class ScheduleEntry {
  const ScheduleEntry({
    required this.id,
    required this.openTime,
    required this.closeTime,
    required this.enabled,
    required this.days,
  });

  /// The RTDB push key. Empty for an entry not yet saved.
  final String id;

  /// "HH:mm" 24-hour.
  final String openTime;
  final String closeTime;
  final bool enabled;

  /// { "mon": true, "tue": false, ... } for keys mon..sun.
  final Map<String, bool> days;

  factory ScheduleEntry.fromMap(String id, Map<String, Object?> map) {
    final rawDays = asMap(map['days']);
    return ScheduleEntry(
      id: id,
      openTime: asString(map['openTime'], '07:30'),
      closeTime: asString(map['closeTime'], '18:00'),
      enabled: asBool(map['enabled'], true),
      days: {for (final k in scheduleDayKeys) k: asBool(rawDays[k])},
    );
  }

  /// A fresh entry with sensible defaults for the "Add schedule" sheet.
  factory ScheduleEntry.blank() => ScheduleEntry(
    id: '',
    openTime: '07:30',
    closeTime: '18:00',
    enabled: true,
    days: {for (final k in scheduleDayKeys) k: true},
  );

  /// Normalises a time to strict `"HH:mm"` 24-hour, zero-padded — the exact
  /// format the ESP32 firmware parses (v2 spec 2.1). `"7:30"` -> `"07:30"`.
  static String normalizeTime(String raw) {
    final parts = raw.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    final hh = h.clamp(0, 23).toString().padLeft(2, '0');
    final mm = m.clamp(0, 59).toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Shape written back to RTDB (no `id` — that's the key). Guaranteed to match
  /// the firmware contract (v2 spec 2.1): zero-padded string times, a real
  /// boolean `enabled`, and every lowercase day key present as an explicit
  /// boolean — regardless of how this entry was constructed.
  Map<String, Object?> toMap() => {
    'openTime': normalizeTime(openTime),
    'closeTime': normalizeTime(closeTime),
    'enabled': enabled,
    'days': {for (final k in scheduleDayKeys) k: days[k] ?? false},
  };

  ScheduleEntry copyWith({
    String? openTime,
    String? closeTime,
    bool? enabled,
    Map<String, bool>? days,
  }) => ScheduleEntry(
    id: id,
    openTime: openTime ?? this.openTime,
    closeTime: closeTime ?? this.closeTime,
    enabled: enabled ?? this.enabled,
    days: days ?? this.days,
  );

  List<String> get activeDayLabels => [
    for (final k in scheduleDayKeys)
      if (days[k] == true) scheduleDayLabels[k]!,
  ];

  /// A compact human summary of the active days ("Every day", "Weekdays", …).
  String get daysSummary {
    final active = activeDayLabels;
    if (active.isEmpty) return 'No days';
    if (active.length == 7) return 'Every day';
    final weekdays = ['mon', 'tue', 'wed', 'thu', 'fri'];
    final weekend = ['sat', 'sun'];
    if (weekdays.every((d) => days[d] == true) &&
        weekend.every((d) => days[d] == false)) {
      return 'Weekdays';
    }
    if (weekend.every((d) => days[d] == true) &&
        weekdays.every((d) => days[d] == false)) {
      return 'Weekends';
    }
    return active.join(' · ');
  }
}
