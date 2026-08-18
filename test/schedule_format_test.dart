// v2 spec 2.1 — the schedule write format is a firmware contract. These tests
// pin the EXACT JSON shape the ESP32 depends on. If any of these fail, the
// firmware cannot read the schedule.
import 'package:flutter_test/flutter_test.dart';
import 'package:karmar/models/schedule_entry.dart';

void main() {
  group('Schedule firmware write format (v2 spec 2.1)', () {
    test('times are zero-padded 24-hour strings', () {
      // Even if an entry is built with an un-padded time, the write is padded.
      final entry = ScheduleEntry.blank().copyWith(
        openTime: '7:30',
        closeTime: '9:05',
      );
      final map = entry.toMap();

      expect(map['openTime'], '07:30');
      expect(map['closeTime'], '09:05');
      expect(map['openTime'], isA<String>());
      expect(map['closeTime'], isA<String>());
    });

    test('enabled is a real boolean, not a string', () {
      final map = ScheduleEntry.blank().toMap();
      expect(map['enabled'], isA<bool>());
      expect(map['enabled'], isNot('true'));
    });

    test('all seven lowercase day keys are present as explicit booleans', () {
      // Build with only two days on; the write must still carry all seven.
      final entry = ScheduleEntry.blank().copyWith(
        days: {for (final k in scheduleDayKeys) k: k == 'mon' || k == 'fri'},
      );
      final days = entry.toMap()['days'] as Map<String, Object?>;

      expect(days.keys.toSet(), {
        'mon',
        'tue',
        'wed',
        'thu',
        'fri',
        'sat',
        'sun',
      });
      for (final k in scheduleDayKeys) {
        expect(days[k], isA<bool>(), reason: '$k must be a boolean');
      }
      expect(days['mon'], true);
      expect(days['fri'], true);
      expect(days['tue'], false);
      expect(days['sun'], false);
    });

    test('the full written object matches the firmware schema exactly', () {
      final entry = ScheduleEntry(
        id: 'pushKey',
        openTime: '6:5',
        closeTime: '18:00',
        enabled: true,
        days: {for (final k in scheduleDayKeys) k: k != 'sat' && k != 'sun'},
      );

      expect(entry.toMap(), {
        'openTime': '06:05',
        'closeTime': '18:00',
        'enabled': true,
        'days': {
          'mon': true,
          'tue': true,
          'wed': true,
          'thu': true,
          'fri': true,
          'sat': false,
          'sun': false,
        },
      });
      // The push key is the RTDB path, never part of the written value.
      expect(entry.toMap().containsKey('id'), isFalse);
    });

    test('normalizeTime clamps and pads defensively', () {
      expect(ScheduleEntry.normalizeTime('7:3'), '07:03');
      expect(ScheduleEntry.normalizeTime('23:59'), '23:59');
      expect(ScheduleEntry.normalizeTime('00:00'), '00:00');
    });
  });
}
