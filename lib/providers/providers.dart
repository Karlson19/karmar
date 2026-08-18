import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/control_state.dart';
import '../models/curtain_position.dart';
import '../models/curtain_settings.dart';
import '../models/device_status.dart';
import '../models/schedule_entry.dart';
import '../models/sensor_data.dart';
import '../models/sensor_reading.dart';
import '../services/curtain_repository.dart';
import '../services/history_store.dart';
import '../utils/device_time.dart';

/// The KARMAR Realtime Database URL (project `karmar-be0e0`, us-central1).
/// Pinned explicitly so the app connects even if a re-downloaded
/// google-services.json is missing `firebase_url`.
const kDatabaseUrl = 'https://karmar-be0e0-default-rtdb.firebaseio.com';

/// The Realtime Database instance, bound to [kDatabaseUrl].
///
/// Offline persistence is enabled so a command issued with no connection (e.g.
/// a voice command during the "wifi disabled" demo) is queued locally and
/// synced when the phone reconnects (v2 Definition of Done).
final firebaseDatabaseProvider = Provider<FirebaseDatabase>((ref) {
  final db = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: kDatabaseUrl,
  );
  try {
    db.setPersistenceEnabled(true);
  } catch (_) {
    // Already enabled (e.g. after a hot restart) — safe to ignore.
  }
  return db;
});

/// The on-device history store (v2 spec 3.2 / 3.4). Null until `main()`
/// overrides it with the opened Hive store, so widget tests and a failed Hive
/// init both degrade to "no history" rather than crashing.
final historyStoreProvider = Provider<HistoryStore?>((ref) => null);

/// The one gateway to the shared database.
final curtainRepositoryProvider = Provider<CurtainRepository>((ref) {
  return CurtainRepository(
    ref.watch(firebaseDatabaseProvider),
    history: ref.watch(historyStoreProvider),
  );
});

/// Records every sensor update into the local time-series (v2 spec 3.4).
/// Watch this once high in the tree to keep it alive.
final historyRecorderProvider = Provider<void>((ref) {
  final store = ref.watch(historyStoreProvider);
  if (store == null) return;
  ref.listen(sensorsProvider, (previous, next) {
    final data = next.value;
    if (data == null || data.lastUpdated <= 0) return;
    store.addReading(
      SensorReading(
        // The firmware may send uptime rather than wall-clock time; without
        // this the reading would date to 1970 and be pruned immediately.
        timestamp: resolveDeviceTimestamp(data.lastUpdated),
        temperature: data.temperature,
        humidity: data.humidity,
        lux: data.lux,
      ),
    );
  }, fireImmediately: true);
});

// ---- One stream provider per schema node (Section 8, step 3) ----------------

final sensorsProvider = StreamProvider<SensorData>((ref) {
  return ref.watch(curtainRepositoryProvider).sensors();
});

final positionProvider = StreamProvider<CurtainPosition>((ref) {
  return ref.watch(curtainRepositoryProvider).position();
});

final deviceProvider = StreamProvider<DeviceStatus>((ref) {
  return ref.watch(curtainRepositoryProvider).device();
});

final controlProvider = StreamProvider<ControlState>((ref) {
  return ref.watch(curtainRepositoryProvider).control();
});

final settingsProvider = StreamProvider<CurtainSettings>((ref) {
  return ref.watch(curtainRepositoryProvider).settings();
});

final schedulesProvider = StreamProvider<List<ScheduleEntry>>((ref) {
  return ref.watch(curtainRepositoryProvider).schedules();
});

/// Whether the ESP32 controller is currently online. Defaults to `false` while
/// the stream is loading or errored, so controls stay safely disabled until a
/// real `true` heartbeat arrives.
final deviceOnlineProvider = Provider<bool>((ref) {
  return ref
      .watch(deviceProvider)
      .maybeWhen(data: (d) => d.online, orElse: () => false);
});
