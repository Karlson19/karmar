import 'package:karmar/models/control_state.dart';
import 'package:karmar/models/curtain_position.dart';
import 'package:karmar/models/curtain_settings.dart';
import 'package:karmar/models/device_status.dart';
import 'package:karmar/models/schedule_entry.dart';
import 'package:karmar/models/sensor_data.dart';
import 'package:karmar/services/curtain_repository.dart';

/// A test double for [CurtainRepository]. Implements the public interface only
/// (the real Firebase-backed `_db` field is private, so it isn't required).
/// Streams are controllable and every write is recorded for assertions.
class FakeCurtainRepository implements CurtainRepository {
  FakeCurtainRepository({
    this.curPosition = CurtainPosition.empty,
    this.curSensor = SensorData.empty,
    this.curDevice = DeviceStatus.empty,
    this.curSettings = CurtainSettings.empty,
    this.curSchedules = const [],
    this.curControl = ControlState.empty,
  });

  CurtainPosition curPosition;
  SensorData curSensor;
  DeviceStatus curDevice;
  CurtainSettings curSettings;
  List<ScheduleEntry> curSchedules;
  ControlState curControl;

  final List<String> commands = [];
  final List<String> sources = [];
  int? lastTarget;

  @override
  Stream<SensorData> sensors() => Stream.value(curSensor);

  @override
  Stream<CurtainPosition> position() => Stream.value(curPosition);

  @override
  Stream<DeviceStatus> device() => Stream.value(curDevice);

  @override
  Stream<ControlState> control() => Stream.value(curControl);

  @override
  Stream<CurtainSettings> settings() => Stream.value(curSettings);

  @override
  Stream<List<ScheduleEntry>> schedules() => Stream.value(curSchedules);

  @override
  Future<void> sendCommand(
    String command, {
    int? targetPosition,
    String source = 'app',
  }) async {
    commands.add(command);
    sources.add(source);
    lastTarget = targetPosition;
  }

  @override
  Future<void> open() => sendCommand('OPEN');
  @override
  Future<void> close() => sendCommand('CLOSE');
  @override
  Future<void> stop() => sendCommand('STOP');
  @override
  Future<void> goTo(int targetPosition) =>
      sendCommand('GOTO', targetPosition: targetPosition);
  @override
  Future<void> calibrateTo(int actualPercent) =>
      sendCommand('CALIBRATE', targetPosition: actualPercent);

  @override
  Future<void> setAutomationEnabled(bool enabled) async {}
  @override
  Future<void> setLuxThreshold(int value) async {}
  @override
  Future<void> setTempThreshold(double value) async {}
  @override
  Future<void> addSchedule(ScheduleEntry entry) async {}
  @override
  Future<void> updateSchedule(ScheduleEntry entry) async {}
  @override
  Future<void> setScheduleEnabled(String id, bool enabled) async {}
  @override
  Future<void> deleteSchedule(String id) async {}
}
