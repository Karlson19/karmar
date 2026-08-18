import 'dart:math' as math;

import '../../models/curtain_event.dart';
import '../../models/schedule_entry.dart';

/// A habit detected in the user's own command history (v2 spec 3.2):
/// "you usually open the curtain around 6:40 am on weekdays".
class LearnedRoutine {
  const LearnedRoutine({
    required this.command,
    required this.days,
    required this.minutes,
    required this.occurrences,
    required this.stdDev,
  });

  /// OPEN or CLOSE — the two intents a schedule can express.
  final String command;

  /// Weekdays this habit covers, 1 = Mon … 7 = Sun.
  final Set<int> days;

  /// Mean minutes since midnight, rounded to the nearest 5.
  final int minutes;

  /// How many logged commands support this pattern.
  final int occurrences;

  /// Spread of those commands, in minutes. Lower means a firmer habit.
  final double stdDev;

  /// Stable identity used to remember dismissals. Deliberately excludes the
  /// exact minute, so a habit drifting by a few minutes is still "the same
  /// suggestion" and stays dismissed.
  String get key {
    final sorted = days.toList()..sort();
    return '$command-${sorted.join(",")}';
  }

  /// "07:30" — the zero-padded form the firmware needs (spec 2.1).
  String get timeHHmm {
    final h = (minutes ~/ 60).clamp(0, 23);
    final m = (minutes % 60).clamp(0, 59);
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  /// "6:40 am" — the friendly form for the suggestion card.
  String get timeLabel {
    final h24 = minutes ~/ 60;
    final m = minutes % 60;
    final suffix = h24 < 12 ? 'am' : 'pm';
    var h12 = h24 % 12;
    if (h12 == 0) h12 = 12;
    return '$h12:${m.toString().padLeft(2, '0')} $suffix';
  }

  /// "weekdays" / "weekends" / "every day" / "Mon, Wed" — reads inside a
  /// sentence, so it is lowercase where it can be.
  String get daysLabel {
    const names = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    if (days.length == 7) return 'every day';
    const weekdays = {1, 2, 3, 4, 5};
    const weekend = {6, 7};
    if (days.length == 5 && days.containsAll(weekdays)) return 'weekdays';
    if (days.length == 2 && days.containsAll(weekend)) return 'weekends';
    final sorted = days.toList()..sort();
    return sorted.map((d) => names[d]).join(', ');
  }

  String get verb => command == 'OPEN' ? 'open' : 'close';

  /// The exact sentence shown on the suggestion card (spec 3.2).
  String get suggestion =>
      'You usually $verb the curtain around $timeLabel on $daysLabel. '
      'Want KARMAR to do it for you?';

  /// Turns the habit into a real schedule entry in the firmware's format.
  /// The unused side of the pair keeps a sensible default so the written entry
  /// is always complete.
  ScheduleEntry toScheduleEntry() {
    const dayKeyByWeekday = {
      1: 'mon',
      2: 'tue',
      3: 'wed',
      4: 'thu',
      5: 'fri',
      6: 'sat',
      7: 'sun',
    };
    return ScheduleEntry(
      id: '',
      openTime: command == 'OPEN' ? timeHHmm : '07:30',
      closeTime: command == 'CLOSE' ? timeHHmm : '18:00',
      enabled: true,
      days: {
        for (final k in scheduleDayKeys)
          k: days.map((d) => dayKeyByWeekday[d]).contains(k),
      },
    );
  }
}

/// Finds habits in the local command log (v2 spec 3.2).
///
/// A pattern only counts when the user has done the same thing on the same
/// weekday at least [minOccurrences] times AND the spread is tight enough
/// ([maxStdDevMinutes]) to be a habit rather than noise. Nothing here ever
/// acts — it only proposes.
abstract final class RoutineLearner {
  static const int minOccurrences = 5;
  static const double maxStdDevMinutes = 30;
  static const int roundToMinutes = 5;

  /// Days whose mean times are within this many minutes are merged into one
  /// suggestion, so five similar weekday habits read as "on weekdays".
  static const int mergeWindowMinutes = 20;

  /// The intents a schedule can express. STOP and GOTO are deliberately
  /// excluded — the firmware schedule only has an open time and a close time.
  static const schedulableCommands = {'OPEN', 'CLOSE'};

  static List<LearnedRoutine> detect(List<CurtainEvent> events) {
    // Group by (command, weekday).
    final groups = <String, List<CurtainEvent>>{};
    for (final e in events) {
      if (!schedulableCommands.contains(e.command)) continue;
      groups.putIfAbsent('${e.command}-${e.dayOfWeek}', () => []).add(e);
    }

    // A per-day pattern: (command, weekday, mean, stdDev, count).
    final perDay =
        <({String command, int day, double mean, double stdDev, int count})>[];

    for (final entry in groups.entries) {
      final list = entry.value;
      if (list.length < minOccurrences) continue;

      final mins = list.map((e) => e.minutesSinceMidnight.toDouble()).toList();
      final mean = mins.reduce((a, b) => a + b) / mins.length;
      final variance =
          mins
              .map((m) => math.pow(m - mean, 2).toDouble())
              .reduce((a, b) => a + b) /
          mins.length;
      final stdDev = math.sqrt(variance);
      if (stdDev >= maxStdDevMinutes) continue; // noise, not a habit

      final parts = entry.key.split('-');
      perDay.add((
        command: parts[0],
        day: int.parse(parts[1]),
        mean: mean,
        stdDev: stdDev,
        count: list.length,
      ));
    }

    return _mergeAdjacentDays(perDay);
  }

  /// Merges same-command days with similar mean times into single routines.
  static List<LearnedRoutine> _mergeAdjacentDays(
    List<({String command, int day, double mean, double stdDev, int count})>
    perDay,
  ) {
    final routines = <LearnedRoutine>[];

    for (final command in schedulableCommands) {
      final forCommand = perDay.where((p) => p.command == command).toList()
        ..sort((a, b) => a.mean.compareTo(b.mean));

      final used = <int>{};
      for (var i = 0; i < forCommand.length; i++) {
        if (used.contains(i)) continue;
        final cluster = [forCommand[i]];
        used.add(i);
        for (var j = i + 1; j < forCommand.length; j++) {
          if (used.contains(j)) continue;
          if ((forCommand[j].mean - forCommand[i].mean).abs() <=
              mergeWindowMinutes) {
            cluster.add(forCommand[j]);
            used.add(j);
          }
        }

        // Weight the merged mean by how much evidence each day contributes.
        final totalCount = cluster.fold<int>(0, (s, p) => s + p.count);
        final weightedMean =
            cluster.fold<double>(0, (s, p) => s + p.mean * p.count) /
            totalCount;
        final worstStdDev = cluster
            .map((p) => p.stdDev)
            .reduce((a, b) => a > b ? a : b);

        routines.add(
          LearnedRoutine(
            command: command,
            days: cluster.map((p) => p.day).toSet(),
            minutes: roundToNearest(weightedMean.round(), roundToMinutes),
            occurrences: totalCount,
            stdDev: worstStdDev,
          ),
        );
      }
    }

    // Strongest evidence first.
    routines.sort((a, b) => b.occurrences.compareTo(a.occurrences));
    return routines;
  }

  static int roundToNearest(int value, int step) =>
      ((value / step).round() * step).clamp(0, 24 * 60 - 1);
}
