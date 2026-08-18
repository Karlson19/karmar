import 'package:firebase_database/firebase_database.dart';

import '../models/control_state.dart';
import '../models/curtain_event.dart';
import '../models/curtain_position.dart';
import '../models/curtain_settings.dart';
import '../models/device_status.dart';
import '../models/parse.dart';
import '../models/schedule_entry.dart';
import '../models/sensor_data.dart';
import 'history_store.dart';

/// The single gateway between the app and the shared Realtime Database.
///
/// Read/write boundary (Section 3):
///  - Reads only:  `sensors/`, `position/`, `device/`
///  - Reads+writes: `control/`, `settings/`, `schedule/`
///
/// The app never talks to the ESP32 directly — everything flows through here.
class CurtainRepository {
  CurtainRepository(this._db, {HistoryStore? history}) : _history = history;

  final FirebaseDatabase _db;

  /// Optional local log. Commands the *user* issues (by tap or by voice) are
  /// recorded here so the routine learner can spot habits (v2 spec 3.2).
  /// Automated sources are deliberately not logged — the app must learn what
  /// the person does, not echo its own automation back at itself.
  final HistoryStore? _history;

  static const _root = 'smartcurtain';

  DatabaseReference get _sensors => _db.ref('$_root/sensors');
  DatabaseReference get _position => _db.ref('$_root/position');
  DatabaseReference get _control => _db.ref('$_root/control');
  DatabaseReference get _settings => _db.ref('$_root/settings');
  DatabaseReference get _schedule => _db.ref('$_root/schedule');
  DatabaseReference get _device => _db.ref('$_root/device');

  // ---- Live reads -----------------------------------------------------------

  Stream<SensorData> sensors() =>
      _sensors.onValue.map((e) => SensorData.fromMap(asMap(e.snapshot.value)));

  Stream<CurtainPosition> position() => _position.onValue.map(
    (e) => CurtainPosition.fromMap(asMap(e.snapshot.value)),
  );

  Stream<DeviceStatus> device() =>
      _device.onValue.map((e) => DeviceStatus.fromMap(asMap(e.snapshot.value)));

  /// The control node, read back to show who last moved the curtain (spec 3.5).
  Stream<ControlState> control() => _control.onValue.map(
    (e) => ControlState.fromMap(asMap(e.snapshot.value)),
  );

  Stream<CurtainSettings> settings() => _settings.onValue.map(
    (e) => CurtainSettings.fromMap(asMap(e.snapshot.value)),
  );

  Stream<List<ScheduleEntry>> schedules() => _schedule.onValue.map((e) {
    final map = asMap(e.snapshot.value);
    final list = [
      for (final entry in map.entries)
        ScheduleEntry.fromMap(entry.key, asMap(entry.value)),
    ];
    // Stable order by open time so the list doesn't jump around on updates.
    list.sort((a, b) => a.openTime.compareTo(b.openTime));
    return list;
  });

  // ---- Control writes -------------------------------------------------------

  /// Every command also stamps `source` and `timestamp=now` (Section 3).
  /// [source] defaults to `"app"` (manual taps); voice/weather/routine writes
  /// pass their own so the override indicator can attribute the move (v2 §1).
  Future<void> sendCommand(
    String command, {
    int? targetPosition,
    String source = 'app',
  }) {
    final payload = <String, Object?>{
      'command': command,
      'source': source,
      'timestamp': ServerValue.timestamp,
      'targetPosition': ?targetPosition,
    };

    // Log only what the person themselves asked for, so the routine learner
    // learns their habits rather than echoing the app's own automation.
    if (_history != null && (source == 'app' || source == 'voice')) {
      _history.addEvent(
        CurtainEvent(
          timestamp: DateTime.now().millisecondsSinceEpoch,
          command: command,
          targetPosition: targetPosition,
        ),
      );
    }

    return _control.update(payload);
  }

  Future<void> open() => sendCommand('OPEN');
  Future<void> close() => sendCommand('CLOSE');
  Future<void> stop() => sendCommand('STOP');

  /// Move to a specific percent-open target.
  Future<void> goTo(int targetPosition) =>
      sendCommand('GOTO', targetPosition: targetPosition.clamp(0, 100));

  /// Tells the controller where the curtain *actually* is, without moving it.
  ///
  /// The ESP32 counts steps open-loop: it assumes the curtain is fully closed
  /// when it boots, and that the motor never skipped. A reboot mid-open (the
  /// firmware restarts itself on WiFi loss) or a skipped step leaves its idea
  /// of the position wrong — and then commands drive the wrong way. This lets
  /// the user re-anchor it to reality.
  ///
  /// Requires the matching firmware handler; see firmware/POSITION_SYNC.md.
  Future<void> calibrateTo(int actualPercent) =>
      sendCommand('CALIBRATE', targetPosition: actualPercent.clamp(0, 100));

  // ---- Settings writes ------------------------------------------------------

  /// Toggling automation also flips `mode` to keep the two in sync (Section 5.4).
  Future<void> setAutomationEnabled(bool enabled) => _settings.update({
    'automationEnabled': enabled,
    'mode': enabled ? 'auto' : 'manual',
  });

  Future<void> setLuxThreshold(int value) =>
      _settings.update({'luxThreshold': value.clamp(0, 4095)});

  Future<void> setTempThreshold(double value) =>
      _settings.update({'tempThreshold': value});

  // ---- Schedule writes ------------------------------------------------------

  Future<void> addSchedule(ScheduleEntry entry) =>
      _schedule.push().set(entry.toMap());

  Future<void> updateSchedule(ScheduleEntry entry) =>
      _schedule.child(entry.id).set(entry.toMap());

  Future<void> setScheduleEnabled(String id, bool enabled) =>
      _schedule.child(id).update({'enabled': enabled});

  Future<void> deleteSchedule(String id) => _schedule.child(id).remove();
}
