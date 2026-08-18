// v2 spec 3.2 — routine learning. The thresholds here are the academic claim
// of the feature (5+ occurrences, std dev under 30 min, mean rounded to 5),
// so they are pinned precisely.
import 'package:flutter_test/flutter_test.dart';
import 'package:karmar/features/routines/routine_learner.dart';
import 'package:karmar/models/curtain_event.dart';

/// An event for [cmd] at [when].
CurtainEvent ev(String cmd, DateTime when) =>
    CurtainEvent(timestamp: when.millisecondsSinceEpoch, command: cmd);

/// The Monday of the week containing [d].
DateTime mondayOf(DateTime d) => d.subtract(Duration(days: d.weekday - 1));

void main() {
  // A fixed reference week so the tests never depend on "today".
  final monday = mondayOf(DateTime(2026, 8, 12));

  group('Occurrence threshold', () {
    test('fewer than 5 occurrences is not a pattern', () {
      final events = [
        for (var week = 0; week < 4; week++)
          ev(
            'OPEN',
            monday
                .subtract(Duration(days: 7 * week))
                .add(const Duration(hours: 6, minutes: 40)),
          ),
      ];
      expect(RoutineLearner.detect(events), isEmpty);
    });

    test('5 occurrences on the same weekday is a pattern', () {
      final events = [
        for (var week = 0; week < 5; week++)
          ev(
            'OPEN',
            monday
                .subtract(Duration(days: 7 * week))
                .add(const Duration(hours: 6, minutes: 40)),
          ),
      ];
      final routines = RoutineLearner.detect(events);
      expect(routines, hasLength(1));
      expect(routines.single.command, 'OPEN');
      expect(routines.single.days, {DateTime.monday});
      expect(routines.single.occurrences, 5);
    });
  });

  group('Mean and spread', () {
    test('mean is rounded to the nearest 5 minutes', () {
      // 6:38, 6:40, 6:42, 6:39, 6:41 -> mean 6:40 exactly.
      const minutes = [38, 40, 42, 39, 41];
      final events = [
        for (var i = 0; i < minutes.length; i++)
          ev(
            'OPEN',
            monday
                .subtract(Duration(days: 7 * i))
                .add(Duration(hours: 6, minutes: minutes[i])),
          ),
      ];
      final r = RoutineLearner.detect(events).single;
      expect(r.minutes, 6 * 60 + 40);
      expect(r.minutes % 5, 0, reason: 'must be rounded to a 5-minute step');
      expect(r.timeLabel, '6:40 am');
      expect(r.timeHHmm, '06:40');
    });

    test('a wide spread is rejected as noise, not a habit', () {
      // 5:00, 7:00, 9:00, 6:00, 11:00 -> std dev ~129 min, far over the limit.
      const hours = [5, 7, 9, 6, 11];
      final events = [
        for (var i = 0; i < hours.length; i++)
          ev(
            'OPEN',
            monday
                .subtract(Duration(days: 7 * i))
                .add(Duration(hours: hours[i])),
          ),
      ];
      expect(RoutineLearner.detect(events), isEmpty);
    });
  });

  group('Day merging', () {
    test('the same habit across Mon-Fri reads as weekdays', () {
      final events = <CurtainEvent>[];
      for (var week = 0; week < 5; week++) {
        for (var day = 0; day < 5; day++) {
          events.add(
            ev(
              'OPEN',
              monday
                  .subtract(Duration(days: 7 * week))
                  .add(Duration(days: day, hours: 6, minutes: 40)),
            ),
          );
        }
      }
      final r = RoutineLearner.detect(events).single;
      expect(r.days, {1, 2, 3, 4, 5});
      expect(r.daysLabel, 'weekdays');
      expect(r.occurrences, 25);
      expect(
        r.suggestion,
        'You usually open the curtain around 6:40 am on weekdays. '
        'Want KARMAR to do it for you?',
      );
    });

    test('habits at very different times stay separate routines', () {
      final events = <CurtainEvent>[];
      for (var week = 0; week < 5; week++) {
        final w = monday.subtract(Duration(days: 7 * week));
        events.add(ev('OPEN', w.add(const Duration(hours: 6, minutes: 40))));
        // Saturday, hours later — a different habit.
        events.add(ev('OPEN', w.add(const Duration(days: 5, hours: 10))));
      }
      final routines = RoutineLearner.detect(events);
      expect(routines, hasLength(2));
      expect(routines.map((r) => r.days).toSet(), {
        {DateTime.monday},
        {DateTime.saturday},
      });
    });
  });

  group('Command filtering', () {
    test('STOP and GOTO are never turned into routines', () {
      final events = <CurtainEvent>[];
      for (var week = 0; week < 8; week++) {
        final w = monday.subtract(Duration(days: 7 * week));
        events.add(ev('STOP', w.add(const Duration(hours: 8))));
        events.add(ev('GOTO', w.add(const Duration(hours: 9))));
      }
      expect(RoutineLearner.detect(events), isEmpty);
    });

    test('OPEN and CLOSE habits are found independently', () {
      final events = <CurtainEvent>[];
      for (var week = 0; week < 5; week++) {
        final w = monday.subtract(Duration(days: 7 * week));
        events.add(ev('OPEN', w.add(const Duration(hours: 7))));
        events.add(ev('CLOSE', w.add(const Duration(hours: 18))));
      }
      final routines = RoutineLearner.detect(events);
      expect(routines.map((r) => r.command).toSet(), {'OPEN', 'CLOSE'});
    });
  });

  group('Accepting a routine writes a firmware-shaped schedule', () {
    test('produces the exact schedule format from spec 2.1', () {
      const routine = LearnedRoutine(
        command: 'OPEN',
        days: {1, 2, 3, 4, 5},
        minutes: 6 * 60 + 40,
        occurrences: 25,
        stdDev: 2,
      );
      expect(routine.toScheduleEntry().toMap(), {
        'openTime': '06:40',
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
    });

    test('a CLOSE routine sets the close time', () {
      const routine = LearnedRoutine(
        command: 'CLOSE',
        days: {6, 7},
        minutes: 18 * 60 + 30,
        occurrences: 10,
        stdDev: 4,
      );
      final map = routine.toScheduleEntry().toMap();
      expect(map['closeTime'], '18:30');
      expect((map['days'] as Map)['sat'], true);
      expect((map['days'] as Map)['mon'], false);
      expect(routine.daysLabel, 'weekends');
    });
  });

  group('Dismissal identity', () {
    test('key ignores minute drift so a dismissal sticks', () {
      const a = LearnedRoutine(
        command: 'OPEN',
        days: {1, 2, 3, 4, 5},
        minutes: 400,
        occurrences: 25,
        stdDev: 2,
      );
      const b = LearnedRoutine(
        command: 'OPEN',
        days: {1, 2, 3, 4, 5},
        minutes: 415, // habit drifted 15 minutes later
        occurrences: 30,
        stdDev: 3,
      );
      expect(a.key, b.key);
    });
  });
}
