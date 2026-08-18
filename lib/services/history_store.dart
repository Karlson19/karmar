import 'package:hive_ce_flutter/hive_flutter.dart';

import '../models/curtain_event.dart';
import '../models/parse.dart';
import '../models/sensor_reading.dart';

/// Local, on-device storage for the sensor time-series and the command log
/// (v2 spec 3.2 and 3.4). Deliberately never written to Firebase — this is the
/// user's own history, and the firmware has no use for it.
///
/// Values are stored as plain maps rather than generated Hive adapters, so
/// there is no build_runner step to keep in sync.
class HistoryStore {
  HistoryStore._(this._readings, this._events, this._dismissals, this._prefs);

  final Box _readings;
  final Box _events;
  final Box _dismissals;
  final Box _prefs;

  static const readingsBox = 'sensor_readings';
  static const eventsBox = 'curtain_events';
  static const dismissalsBox = 'routine_dismissals';
  static const prefsBox = 'local_prefs';

  /// Weather pre-emption is opt-in and off by default (v2 spec 3.3: "do not
  /// surprise people with it").
  static const weatherEnabledKey = 'weatherEnabled';

  /// How long history is kept before pruning (spec 3.4).
  static const retention = Duration(days: 7);

  /// How long a dismissed suggestion stays quiet (spec 3.2).
  static const dismissalPeriod = Duration(days: 7);

  /// Minimum gap between stored readings, so a chatty sensor cannot flood the
  /// box. Well under the chart's resolution.
  static const minReadingGap = Duration(minutes: 1);

  static Future<HistoryStore> open() async {
    await Hive.initFlutter();
    final readings = await Hive.openBox(readingsBox);
    final events = await Hive.openBox(eventsBox);
    final dismissals = await Hive.openBox(dismissalsBox);
    final prefs = await Hive.openBox(prefsBox);
    return HistoryStore._(readings, events, dismissals, prefs);
  }

  // ---- local preferences ------------------------------------------------------

  bool getBool(String key, {bool fallback = false}) =>
      asBool(_prefs.get(key), fallback);

  Future<void> setBool(String key, bool value) => _prefs.put(key, value);

  // ---- sensor time-series ----------------------------------------------------

  /// Appends a reading, skipping duplicates and over-frequent writes. Returns
  /// true if it was stored.
  bool addReading(SensorReading reading) {
    if (reading.timestamp <= 0) return false;
    // Readings are appended in order, so the box's last value is the newest —
    // no need to materialise and sort the whole series on every write.
    if (_readings.isNotEmpty) {
      final lastTs = asInt(asMap(_readings.getAt(_readings.length - 1))['t']);
      if (reading.timestamp == lastTs) return false;
      if ((reading.timestamp - lastTs).abs() < minReadingGap.inMilliseconds) {
        return false;
      }
    }
    _readings.add(reading.toMap());
    _prune(_readings);
    return true;
  }

  List<SensorReading> get readings {
    final list = [
      for (final v in _readings.values) SensorReading.fromMap(asMap(v)),
    ];
    list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return list;
  }

  /// Readings inside the last [window], oldest first.
  List<SensorReading> readingsWithin(Duration window) {
    final cutoff = DateTime.now().subtract(window).millisecondsSinceEpoch;
    return readings.where((r) => r.timestamp >= cutoff).toList();
  }

  // ---- command log ------------------------------------------------------------

  void addEvent(CurtainEvent event) {
    _events.add(event.toMap());
    _prune(_events);
  }

  List<CurtainEvent> get events {
    final list = [
      for (final v in _events.values) CurtainEvent.fromMap(asMap(v)),
    ];
    list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return list;
  }

  List<CurtainEvent> eventsWithin(Duration window) {
    final cutoff = DateTime.now().subtract(window).millisecondsSinceEpoch;
    return events.where((e) => e.timestamp >= cutoff).toList();
  }

  // ---- routine dismissals -----------------------------------------------------

  /// Remembers that the user said "not now" to a suggestion.
  Future<void> dismissRoutine(String key) =>
      _dismissals.put(key, DateTime.now().millisecondsSinceEpoch);

  /// True while a dismissal is still in force (spec 3.2: at least 7 days).
  bool isDismissed(String key) {
    final at = _dismissals.get(key);
    if (at == null) return false;
    final since = DateTime.now().millisecondsSinceEpoch - asInt(at);
    return since < dismissalPeriod.inMilliseconds;
  }

  /// Marks a routine as accepted so it is never suggested again.
  Future<void> acceptRoutine(String key) =>
      // Far-future stamp: the suggestion has become a real schedule.
      _dismissals.put(key, DateTime.now().millisecondsSinceEpoch + _tenYears);

  static const _tenYears = 315360000000;

  // ---- housekeeping -----------------------------------------------------------

  /// Drops anything older than [retention] (spec 3.4).
  void _prune(Box box) {
    final cutoff = DateTime.now().subtract(retention).millisecondsSinceEpoch;
    final stale = <dynamic>[];
    for (final key in box.keys) {
      final t = asInt(asMap(box.get(key))['t']);
      if (t > 0 && t < cutoff) stale.add(key);
    }
    if (stale.isNotEmpty) box.deleteAll(stale);
  }

  /// Test/debug helper.
  Future<void> clear() async {
    await _readings.clear();
    await _events.clear();
    await _dismissals.clear();
    await _prefs.clear();
  }
}
