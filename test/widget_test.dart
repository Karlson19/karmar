import 'package:flutter_test/flutter_test.dart';
import 'package:karmar/models/curtain_position.dart';
import 'package:karmar/models/device_status.dart';
import 'package:karmar/models/schedule_entry.dart';
import 'package:karmar/models/sensor_data.dart';
import 'package:karmar/utils/relative_time.dart';

void main() {
  group('SensorData parsing', () {
    test('handles int/double/string and missing values', () {
      final s = SensorData.fromMap({
        'temperature': 28,
        'humidity': '65.5',
        'lux': 900,
      });
      expect(s.temperature, 28.0);
      expect(s.humidity, 65.5);
      expect(s.lux, 900);
      expect(s.lastUpdated, 0); // missing -> fallback
    });

    test('lux label thresholds (Section 5.1)', () {
      expect(SensorData.fromMap({'lux': 0}).lightLevel, LightLevel.dark);
      expect(SensorData.fromMap({'lux': 799}).lightLevel, LightLevel.dark);
      expect(SensorData.fromMap({'lux': 800}).lightLevel, LightLevel.dim);
      expect(SensorData.fromMap({'lux': 2199}).lightLevel, LightLevel.dim);
      expect(SensorData.fromMap({'lux': 2200}).lightLevel, LightLevel.bright);
      expect(SensorData.fromMap({'lux': 3199}).lightLevel, LightLevel.bright);
      expect(
        SensorData.fromMap({'lux': 3200}).lightLevel,
        LightLevel.veryBright,
      );
    });
  });

  group('CurtainPosition parsing', () {
    test('clamps current and maps state', () {
      final p = CurtainPosition.fromMap({'current': 140, 'state': 'moving'});
      expect(p.current, 100);
      expect(p.state, CurtainState.moving);
      expect(p.state.isMoving, isTrue);
    });

    test('unknown state falls back to partial', () {
      expect(
        CurtainPosition.fromMap({'state': 'wat'}).state,
        CurtainState.partial,
      );
    });
  });

  group('DeviceStatus', () {
    test('defaults to offline when node absent', () {
      final d = DeviceStatus.fromMap({});
      expect(d.online, isFalse);
      expect(d.wifiQuality, WifiQuality.none);
    });

    test('wifi quality buckets', () {
      expect(
        DeviceStatus.fromMap({'wifiStrength': -50}).wifiQuality,
        WifiQuality.strong,
      );
      expect(
        DeviceStatus.fromMap({'wifiStrength': -62}).wifiQuality,
        WifiQuality.good,
      );
      expect(
        DeviceStatus.fromMap({'wifiStrength': -70}).wifiQuality,
        WifiQuality.fair,
      );
      expect(
        DeviceStatus.fromMap({'wifiStrength': -85}).wifiQuality,
        WifiQuality.weak,
      );
    });
  });

  group('ScheduleEntry', () {
    test('round-trips through map with all day keys', () {
      final e = ScheduleEntry.fromMap('abc', {
        'openTime': '07:30',
        'closeTime': '18:00',
        'enabled': true,
        'days': {'mon': true, 'sat': true},
      });
      expect(e.id, 'abc');
      expect(e.days.length, 7);
      expect(e.days['mon'], isTrue);
      expect(e.days['tue'], isFalse);
      expect(e.toMap()['openTime'], '07:30');
    });

    test('days summary', () {
      ScheduleEntry withDays(List<String> on) => ScheduleEntry.blank().copyWith(
        days: {for (final k in scheduleDayKeys) k: on.contains(k)},
      );
      expect(withDays(scheduleDayKeys).daysSummary, 'Every day');
      expect(
        withDays(['mon', 'tue', 'wed', 'thu', 'fri']).daysSummary,
        'Weekdays',
      );
      expect(withDays(['sat', 'sun']).daysSummary, 'Weekends');
      expect(withDays([]).daysSummary, 'No days');
    });
  });

  group('relativeTime', () {
    test('formats common ranges', () {
      final now = DateTime(2026, 7, 14, 12, 0, 0);
      String ago(Duration d) =>
          relativeTime(now.subtract(d).millisecondsSinceEpoch, now: now);
      expect(relativeTime(0), 'never');
      expect(ago(const Duration(seconds: 2)), 'just now');
      expect(ago(const Duration(seconds: 4)), 'just now');
      expect(ago(const Duration(seconds: 30)), '30s ago');
      expect(ago(const Duration(minutes: 5)), '5m ago');
      expect(ago(const Duration(hours: 3)), '3h ago');
      expect(ago(const Duration(days: 2)), '2d ago');
    });
  });
}
